<script setup lang="ts">
import { CASE_TEXT, FRAMING_LABELS } from '@/copy'

import InfoPopover from './InfoPopover.vue'

defineProps<{
  code: string
  patientSummary: string
  framing: string
  opening: string
}>()
</script>

<template>
  <!-- Opens on click: a hover popover kept appearing while the pointer crossed the list. -->
  <InfoPopover mode="click">
    <template #trigger="{ open, toggle, panelId }">
      <button
        type="button"
        class="cursor-pointer text-left underline decoration-dotted underline-offset-4 hover:text-ink"
        :aria-expanded="open"
        :aria-controls="panelId"
        data-testid="case-trigger"
        @click="toggle"
      >
        <slot>Case {{ code }}</slot>
      </button>
    </template>
    <!-- What the case is about first; the text itself only after it. -->
    <div v-if="patientSummary">
      <p class="eyebrow">{{ CASE_TEXT.summaryHeading }}</p>
      <p class="mt-1 text-ink" data-testid="case-summary">{{ patientSummary }}</p>
    </div>
    <p class="text-muted" data-testid="case-framing">
      {{ CASE_TEXT.textType }}: {{ FRAMING_LABELS[framing] ?? framing }}
    </p>
    <div class="border-t border-line pt-2">
      <p class="eyebrow">Opening</p>
      <p class="mt-1 font-serif text-ink" data-testid="case-opening">{{ opening }}</p>
    </div>
  </InfoPopover>
</template>
