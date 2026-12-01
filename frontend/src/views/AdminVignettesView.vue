<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { RouterLink } from 'vue-router'

import { openingWords } from '@/admin/vignetteForm'
import { api, type VignetteAdminView } from '@/api/client'
import CaseCard from '@/components/CaseCard.vue'
import { describeAdminError } from '@/copy'

const STATUS = { draft: 'Draft', published: 'Published', retired: 'Retired' }

const vignettes = ref<VignetteAdminView[]>([])
const loading = ref(true)
const error = ref('')

onMounted(async () => {
  try {
    const { data } = await api.GET('/api/v1/vignettes')
    vignettes.value = data ?? []
  } catch (e) {
    error.value = describeAdminError(e)
  } finally {
    loading.value = false
  }
})
</script>

<template>
  <div>
    <div class="flex flex-wrap items-center justify-between gap-4">
      <h1>All cases</h1>
      <RouterLink to="/vignettes/new" class="btn hover:no-underline">New vignette</RouterLink>
    </div>

    <p v-if="error" class="alert mt-6" role="alert">{{ error }}</p>
    <p v-if="loading" class="mt-6 text-muted">Loading…</p>
    <p v-else-if="!vignettes.length && !error" class="mt-6 text-muted">
      No vignettes yet. Write the first one to start assigning it to experts.
    </p>

    <table v-else-if="vignettes.length" class="mt-8 w-full border-collapse text-left text-sm">
      <thead>
        <tr class="border-b border-line text-muted">
          <th scope="col" class="py-2 pr-4 font-medium">Vignette</th>
          <th scope="col" class="py-2 pr-4 font-medium">Patient</th>
          <th scope="col" class="py-2 pr-4 font-medium">Status</th>
          <th scope="col" class="py-2"><span class="sr-only">Actions</span></th>
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="vignette in vignettes"
          :key="vignette.id"
          class="border-b border-line"
          data-testid="vignette"
        >
          <td class="py-3 pr-4 whitespace-nowrap">
            <span class="font-serif text-lg">
              <CaseCard
                :code="vignette.code"
                :patient-summary="vignette.patient_summary"
                :framing="vignette.framing"
                :opening="openingWords(vignette.text)"
              >
                {{ vignette.code }}
              </CaseCard>
            </span>
          </td>
          <td class="py-3 pr-4 text-muted" data-testid="summary">
            <span class="line-clamp-2">{{ vignette.patient_summary || '—' }}</span>
          </td>
          <td class="py-3 pr-4">{{ STATUS[vignette.status] }}</td>
          <td class="py-3 text-right">
            <RouterLink
              :to="`/vignettes/${vignette.id}`"
              class="btn-quiet !px-3 !py-1 hover:no-underline"
              data-testid="details"
            >
              Details
            </RouterLink>
          </td>
        </tr>
      </tbody>
    </table>
  </div>
</template>
