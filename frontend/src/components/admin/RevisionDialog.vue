<script setup lang="ts">
import { computed, ref } from 'vue'

import { api, type AssignmentSummary } from '@/api/client'
import ConfirmDialog from '@/components/answering/ConfirmDialog.vue'
import { describeAdminError, HOME } from '@/copy'

/** Sends ingested answers back to their author with what to change, per answer. The knowledge
 * base keeps them as they are until the new round is ingested (app/knowledge/revision.py). */
const props = defineProps<{
  assignment: Pick<AssignmentSummary, 'id' | 'expert_pseudonym' | 'vignette_code'>
}>()
const emit = defineEmits<{ done: []; cancel: [] }>()

// Q6 is a rating: nothing to revise in the knowledge base.
const QUESTIONS = HOME.more.questions.slice(0, 5).map((q) => ({
  id: q.term.split(' ')[0] as 'Q1' | 'Q2' | 'Q3' | 'Q4' | 'Q5',
  label: q.term,
}))

const comments = ref<Record<string, string>>({})
const error = ref('')
const written = computed(() =>
  QUESTIONS.filter((q) => comments.value[q.id]?.trim()).map((q) => ({
    question_id: q.id,
    comment: comments.value[q.id]!.trim(),
  })),
)

async function send() {
  if (!written.value.length) {
    error.value = 'Say what should change in at least one answer.'
    return
  }
  try {
    await api.POST('/api/v1/assignments/{assignment_id}/revise', {
      params: { path: { assignment_id: props.assignment.id } },
      body: { comments: written.value },
    })
    emit('done')
  } catch (e) {
    error.value = describeAdminError(e)
  }
}
</script>

<template>
  <ConfirmDialog
    title="Revise this knowledge?"
    confirm-label="Send for revision"
    cancel-label="Keep as it is"
    @confirm="send"
    @cancel="emit('cancel')"
  >
    <p>
      {{ assignment.expert_pseudonym }}'s answers on case {{ assignment.vignette_code }} go back to
      them with your comments, then through review again. Until the revised answers are approved and
      ingested, the knowledge base keeps the current ones.
    </p>
    <label v-for="q in QUESTIONS" :key="q.id" class="block">
      <span class="text-muted">{{ q.label }}</span>
      <textarea
        v-model="comments[q.id]"
        class="field mt-1 w-full"
        rows="2"
        :data-testid="`revise-${q.id}`"
      />
    </label>
    <p v-if="error" class="alert" role="alert">{{ error }}</p>
  </ConfirmDialog>
</template>
