<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'

import { api, ApiError, type AssignmentSummary, type State } from '@/api/client'
import CreateAssignmentDialog from '@/components/admin/CreateAssignmentDialog.vue'
import RevisionDialog from '@/components/admin/RevisionDialog.vue'
import ConfirmDialog from '@/components/answering/ConfirmDialog.vue'
import CaseCard from '@/components/CaseCard.vue'
import LoadingSpinner from '@/components/LoadingSpinner.vue'
import PageIntro from '@/components/PageIntro.vue'
import PseudonymChip from '@/components/PseudonymChip.vue'
import { ASSIGNMENT_STATE_LABELS, CASES_INTRO, describeAdminError } from '@/copy'
import { useAuthStore } from '@/stores/auth'

const POLL_MS = 10_000

const auth = useAuthStore()
const route = useRoute()
const router = useRouter()

const assignments = ref<AssignmentSummary[]>([])
const loading = ref(true)
const error = ref('')
let timer: ReturnType<typeof setTimeout> | undefined
let stopped = false

const isAdmin = computed(() => auth.role === 'admin')
const justSubmitted = computed(() => route.query.submitted)
const justSent = computed(() => route.query.sent)
const creating = ref(false)
const NO_FILTERS = { state: '', expert: '', vignette: '' }
const filters = ref({ ...NO_FILTERS })

/** One dropdown per column: what it filters on, and the values that exist in the list. */
const FILTERS = [
  { key: 'state', label: 'Status', of: (a: AssignmentSummary) => a.state },
  { key: 'expert', label: 'Expert', of: (a: AssignmentSummary) => a.expert_pseudonym },
  { key: 'vignette', label: 'Case', of: (a: AssignmentSummary) => a.vignette_code },
] as const
const filterOptions = computed(() =>
  FILTERS.map((f) => ({
    ...f,
    options: [...new Set(assignments.value.map(f.of))].sort().map((value) => ({
      value,
      label: f.key === 'state' ? ASSIGNMENT_STATE_LABELS[value as State] : value,
    })),
  })),
)
const filtering = computed(() => Object.values(filters.value).some(Boolean))
const shown = computed(() =>
  assignments.value.filter((a) =>
    FILTERS.every((f) => !filters.value[f.key] || f.of(a) === filters.value[f.key]),
  ),
)
const clearFilters = () => (filters.value = { ...NO_FILTERS })

/** The admin's list is one box per case, each with its experts; closed by default. */
const opened = ref(new Set<string>())
const cases = computed(() => {
  const byCase = new Map<string, AssignmentSummary[]>()
  for (const a of shown.value)
    byCase.set(a.vignette_code, [...(byCase.get(a.vignette_code) ?? []), a])
  return [...byCase.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([code, rows]) => ({
      code,
      first: rows[0]!,
      rows: rows.sort((a, b) => a.expert_pseudonym.localeCompare(b.expert_pseudonym)),
      // What waits on the admin: a decision to make or a failed job to retry.
      needsYou: rows.filter((a) =>
        a.allowed_actions.some((x) => x === 'decide_answers' || x === 'retry'),
      ).length,
      running: rows.some((a) => a.job_running),
    }))
})
const allOpen = computed(() => cases.value.every((c) => opened.value.has(c.code)))
function toggle(code: string) {
  const next = new Set(opened.value)
  if (!next.delete(code)) next.add(code)
  opened.value = next
}
const setAll = (open: boolean) =>
  (opened.value = open ? new Set(cases.value.map((c) => c.code)) : new Set())
// Filtering is looking for rows: the cases that still have some open to show them.
watch(
  filters,
  () => {
    if (filtering.value)
      opened.value = new Set([...opened.value, ...cases.value.map((c) => c.code)])
  },
  { deep: true },
)
const cancelling = ref<AssignmentSummary | null>(null)
const revising = ref<AssignmentSummary | null>(null)
const discarding = ref<AssignmentSummary | null>(null)
const ACTION_BUTTONS = ['decide_answers', 'retry', 'cancel', 'revise', 'discard_revision']

/** The admin's buttons are the actions an assignment allows; the rest are the expert's. */
async function run(call: () => Promise<unknown>) {
  error.value = ''
  let refused = ''
  try {
    await call()
  } catch (e) {
    refused = describeAdminError(e)
  }
  await refresh() // a good reload clears `error`, so the reason is set after it
  if (refused) error.value = refused
}

function retry(a: AssignmentSummary) {
  return run(() =>
    api.POST('/api/v1/assignments/{assignment_id}/retry', {
      params: { path: { assignment_id: a.id } },
    }),
  )
}

function cancel() {
  const a = cancelling.value
  cancelling.value = null
  if (!a) return
  return run(() =>
    api.POST('/api/v1/assignments/{assignment_id}/cancel', {
      params: { path: { assignment_id: a.id } },
    }),
  )
}

function discard() {
  const a = discarding.value
  discarding.value = null
  if (!a) return
  return run(() =>
    api.POST('/api/v1/assignments/{assignment_id}/discard-revision', {
      params: { path: { assignment_id: a.id } },
    }),
  )
}

function revised() {
  revising.value = null
  return refresh()
}

function created() {
  creating.value = false
  return refresh()
}

/** For an expert, everything after review starts is the same thing: it's out of their hands. */
function expertStatus(state: AssignmentSummary['state']): string {
  if (state === 'assigned') return 'Not started'
  if (state === 'in_progress') return 'In progress'
  if (state === 'cancelled') return 'Cancelled'
  if (state === 'proofreading') return 'Proofreading…'
  if (state === 'proofread_check') return 'Ready to check'
  return 'In review'
}

function openLabel(state: AssignmentSummary['state']): string | null {
  if (state === 'assigned') return 'Start'
  if (state === 'in_progress') return 'Continue'
  if (state === 'cancelled') return null
  if (state === 'proofread_check') return 'Check'
  return 'View'
}

async function refresh() {
  clearTimeout(timer)
  try {
    const { data } = await api.GET('/api/v1/assignments')
    assignments.value = data ?? []
    error.value = ''
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) return
    error.value = describeAdminError(e)
  } finally {
    loading.value = false
  }
  // Only while a background job is about to change a state. A failed refresh tries again too.
  if (!stopped && (error.value || assignments.value.some((a) => a.job_running))) {
    timer = setTimeout(refresh, POLL_MS)
  }
}

/** From a knowledge unit's "Send for revision": open that assignment's case and its dialog. */
async function openRevision(id: string) {
  await router.replace({ query: { ...route.query, revise: undefined } })
  const a = assignments.value.find((x) => x.id === id)
  if (!a) {
    error.value = "That assignment isn't in the list."
    return
  }
  opened.value = new Set([...opened.value, a.vignette_code])
  await nextTick()
  document.getElementById(`case-${a.vignette_code}`)?.scrollIntoView?.({ block: 'start' })
  if (a.allowed_actions.includes('revise')) revising.value = a
  else
    error.value =
      `${a.expert_pseudonym}'s answers on case ${a.vignette_code} can't be sent for revision ` +
      `now (${ASSIGNMENT_STATE_LABELS[a.state]}).`
}

onMounted(async () => {
  await refresh()
  const id = route.query.revise
  if (isAdmin.value && typeof id === 'string') await openRevision(id)
})
onUnmounted(() => {
  stopped = true
  clearTimeout(timer)
})
</script>

<template>
  <div>
    <!-- The nav calls an expert's assignments "My cases": they only ever see their own. -->
    <div class="flex flex-wrap items-baseline justify-between gap-4">
      <h1>{{ isAdmin ? 'Assignments' : 'My cases' }}</h1>
      <button
        v-if="isAdmin"
        type="button"
        class="btn"
        data-testid="create-assignment"
        @click="creating = true"
      >
        Create new assignment
      </button>
    </div>
    <PageIntro
      class="mt-2"
      :lead="CASES_INTRO[auth.role].lead"
      :more-to="isAdmin ? undefined : '/about#my-cases'"
      testid="page-intro"
    />

    <p v-if="justSubmitted" class="mt-4 text-ink" role="status">
      Case {{ justSubmitted }} submitted for proofreading. In a minute or two it is ready for you to
      check: you then see the edited text, can change it, and submit it for review.
    </p>
    <p v-if="justSent" class="mt-4 text-ink" role="status">
      Case {{ justSent }} sent for review. Thank you.
    </p>
    <p v-if="error" class="alert mt-6" role="alert">{{ error }}</p>
    <p v-if="loading" class="mt-6 text-muted">Loading…</p>
    <p v-else-if="!assignments.length && !error" class="mt-6 text-muted" data-testid="empty">
      {{
        isAdmin
          ? 'No assignments yet.'
          : "No cases yet. You'll see them here once the study team assigns them."
      }}
    </p>

    <div
      v-if="!loading && assignments.length && isAdmin"
      class="mt-8 flex flex-wrap items-end gap-x-4 gap-y-2 text-sm"
      data-testid="filters"
    >
      <label v-for="f in filterOptions" :key="f.key"
        >{{ f.label }}
        <select v-model="filters[f.key]" class="field" :data-testid="`filter-${f.key}`">
          <option value="">All</option>
          <option v-for="o in f.options" :key="o.value" :value="o.value">{{ o.label }}</option>
        </select>
      </label>
      <button
        v-if="filtering"
        type="button"
        class="btn-quiet"
        data-testid="clear-filters"
        @click="clearFilters"
      >
        Clear filters
      </button>
      <span class="pb-2 text-muted" data-testid="filter-count"
        >Showing {{ shown.length }} of {{ assignments.length }}</span
      >
    </div>
    <p
      v-if="!loading && assignments.length && isAdmin && !shown.length"
      class="mt-6 text-muted"
      data-testid="no-match"
    >
      No assignments match these filters.
    </p>

    <div v-if="!loading && shown.length && isAdmin" class="mt-6">
      <div class="flex justify-end">
        <button
          v-if="cases.length > 1"
          type="button"
          class="text-sm text-action underline-offset-2 hover:text-action-hover hover:underline"
          data-testid="toggle-all"
          @click="setAll(!allOpen)"
        >
          {{ allOpen ? 'Collapse all' : 'Expand all' }}
        </button>
      </div>
      <section
        v-for="c in cases"
        :id="`case-${c.code}`"
        :key="c.code"
        class="card mt-3 scroll-mt-4"
        data-testid="case"
      >
        <div
          class="group flex cursor-pointer flex-wrap items-center gap-x-3 gap-y-1 rounded-md px-4 py-3 hover:bg-page"
          @click="toggle(c.code)"
        >
          <svg
            viewBox="0 0 16 16"
            width="14"
            height="14"
            fill="none"
            aria-hidden="true"
            class="shrink-0 text-muted transition-transform duration-150 group-hover:text-action motion-reduce:transition-none"
            :class="opened.has(c.code) ? 'rotate-90' : ''"
          >
            <path
              d="M6 3.5L10.5 8 6 12.5"
              stroke="currentColor"
              stroke-width="2"
              stroke-linecap="round"
              stroke-linejoin="round"
            />
          </svg>
          <span class="font-serif text-lg text-ink" @click.stop>
            <CaseCard
              :code="c.code"
              :patient-summary="c.first.patient_summary"
              :framing="c.first.framing"
              :opening="c.first.opening"
            />
          </span>
          <span class="text-sm text-muted" data-testid="case-counts">
            {{ c.rows.length }} {{ c.rows.length === 1 ? 'expert' : 'experts' }}
          </span>
          <span
            v-if="c.needsYou"
            class="rounded-full bg-action/10 px-2 py-0.5 text-xs font-medium text-action"
            data-testid="needs-you"
            >{{ c.needsYou }} {{ c.needsYou === 1 ? 'needs' : 'need' }} you</span
          >
          <LoadingSpinner v-if="c.running" :size="14" />
          <button
            type="button"
            class="ml-auto text-xs font-medium text-action"
            :aria-expanded="opened.has(c.code)"
            :aria-controls="`rows-${c.code}`"
            data-testid="case-toggle"
            @click.stop="toggle(c.code)"
          >
            {{ opened.has(c.code) ? 'Hide' : 'Show' }}
          </button>
        </div>
        <ul
          v-if="opened.has(c.code)"
          :id="`rows-${c.code}`"
          class="divide-y divide-line border-t border-line text-sm"
        >
          <li
            v-for="assignment in c.rows"
            :key="assignment.id"
            class="flex flex-wrap items-center gap-x-4 gap-y-2 px-4 py-3"
            data-testid="assignment"
          >
            <PseudonymChip :pseudonym="assignment.expert_pseudonym" />
            <span class="flex items-center gap-2" data-testid="state">
              <LoadingSpinner v-if="assignment.job_running" :size="16" />
              {{ ASSIGNMENT_STATE_LABELS[assignment.state] }}
            </span>
            <span class="ml-auto" data-testid="actions">
              <span class="flex flex-wrap items-center gap-2">
                <RouterLink
                  v-if="assignment.allowed_actions.includes('decide_answers')"
                  :to="`/reviews/${assignment.id}`"
                  class="btn !px-3 !py-1 hover:no-underline"
                  data-testid="decide"
                >
                  Decide
                </RouterLink>
                <button
                  v-if="assignment.allowed_actions.includes('retry')"
                  type="button"
                  class="btn-quiet !px-3 !py-1"
                  data-testid="retry"
                  @click="retry(assignment)"
                >
                  Retry
                </button>
                <button
                  v-if="assignment.allowed_actions.includes('cancel')"
                  type="button"
                  class="btn-quiet !px-3 !py-1"
                  data-testid="cancel"
                  @click="cancelling = assignment"
                >
                  Cancel
                </button>
                <button
                  v-if="assignment.allowed_actions.includes('revise')"
                  type="button"
                  class="btn-quiet !px-3 !py-1"
                  data-testid="revise"
                  @click="revising = assignment"
                >
                  Revise
                </button>
                <button
                  v-if="assignment.allowed_actions.includes('discard_revision')"
                  type="button"
                  class="btn-quiet !px-3 !py-1"
                  data-testid="discard-revision"
                  @click="discarding = assignment"
                >
                  Discard revision
                </button>
                <span
                  v-if="!ACTION_BUTTONS.some((a) => assignment.allowed_actions.includes(a))"
                  class="text-muted"
                  >-</span
                >
              </span>
            </span>
          </li>
        </ul>
      </section>
    </div>

    <ul
      v-else-if="assignments.length && !isAdmin"
      class="mt-8 divide-y divide-line border-y border-line"
    >
      <li
        v-for="assignment in assignments"
        :key="assignment.id"
        class="flex items-center gap-4 py-3"
        data-testid="assignment"
      >
        <span class="flex-1 font-serif text-xl text-ink">
          <CaseCard
            :code="assignment.vignette_code"
            :patient-summary="assignment.patient_summary"
            :framing="assignment.framing"
            :opening="assignment.opening"
          />
        </span>
        <span class="flex items-center gap-2 text-sm text-muted" data-testid="state">
          <LoadingSpinner v-if="assignment.state === 'proofreading'" :size="16" />
          {{ expertStatus(assignment.state) }}
        </span>
        <span class="w-24 text-right">
          <RouterLink
            v-if="openLabel(assignment.state)"
            :to="`/assignments/${assignment.id}`"
            class="hover:no-underline"
            :class="openLabel(assignment.state) === 'View' ? 'btn-quiet' : 'btn'"
            data-testid="open"
          >
            {{ openLabel(assignment.state) }}
          </RouterLink>
        </span>
      </li>
    </ul>

    <CreateAssignmentDialog
      v-if="creating"
      :assignments="assignments"
      @done="created"
      @cancel="creating = false"
    />
    <RevisionDialog
      v-if="revising"
      :assignment="revising"
      @done="revised"
      @cancel="revising = null"
    />
    <ConfirmDialog
      v-if="discarding"
      title="Discard this revision?"
      confirm-label="Discard revision"
      cancel-label="Keep revising"
      danger
      @confirm="discard"
      @cancel="discarding = null"
    >
      <p>
        The revised answers of {{ discarding.expert_pseudonym }} on case
        {{ discarding.vignette_code }} won't be used. The knowledge base keeps the answers it has.
      </p>
    </ConfirmDialog>
    <ConfirmDialog
      v-if="cancelling"
      title="Cancel this assignment?"
      confirm-label="Cancel assignment"
      cancel-label="Keep assignment"
      danger
      @confirm="cancel"
      @cancel="cancelling = null"
    >
      <p>
        {{ cancelling.expert_pseudonym }} will no longer work on case
        {{ cancelling.vignette_code }}. Anything written or submitted so far won't be used.
      </p>
    </ConfirmDialog>
  </div>
</template>
