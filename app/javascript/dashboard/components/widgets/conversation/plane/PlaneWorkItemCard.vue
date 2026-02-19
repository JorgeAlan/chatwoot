<script setup>
import { computed } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  workItem: {
    type: Object,
    required: true,
  },
});

const emit = defineEmits(['unlink', 'resync']);

const stateLabel = computed(
  () => props.workItem.state_name || props.workItem.state_group || 'Backlog'
);

const stateClasses = computed(() => {
  const group = String(props.workItem.state_group || '').toLowerCase();
  if (group === 'started') return 'bg-yellow-3 text-yellow-11';
  if (group === 'completed') return 'bg-green-3 text-green-11';
  if (group === 'cancelled') return 'bg-n-slate-4 text-n-slate-11';
  return 'bg-n-slate-3 text-n-slate-11';
});

const openWorkItem = () => {
  if (!props.workItem.url) return;
  window.open(props.workItem.url, '_blank');
};

const unlinkWorkItem = () => {
  emit('unlink');
};

const resyncWorkItem = () => {
  emit('resync');
};
</script>

<template>
  <div class="flex flex-col gap-3 p-4 border rounded-xl border-n-weak">
    <div class="flex items-center justify-between gap-2">
      <button
        class="flex items-center gap-2 text-xs font-medium transition-colors text-n-slate-12 hover:text-n-slate-10"
        @click="openWorkItem"
      >
        <img
          :src="'/dashboard/images/integrations/plane.png'"
          class="w-4 h-4 rounded-sm dark:hidden"
        />
        <img
          :src="'/dashboard/images/integrations/plane-dark.png'"
          class="hidden w-4 h-4 rounded-sm dark:block"
        />
        <span>{{ workItem.identifier || workItem.work_item_id }}</span>
      </button>
      <span
        class="px-2 py-1 text-xs font-medium rounded-full"
        :class="stateClasses"
      >
        {{ stateLabel }}
      </span>
    </div>

    <p class="text-sm font-medium text-n-slate-12">
      {{ workItem.title || $t('INTEGRATION_SETTINGS.PLANE.NO_TITLE') }}
    </p>

    <div class="flex items-center gap-1">
      <Button
        xs
        ghost
        slate
        icon="i-lucide-arrow-up-right"
        :label="$t('INTEGRATION_SETTINGS.PLANE.OPEN_IN_PLANE')"
        @click="openWorkItem"
      />
      <Button
        xs
        ghost
        slate
        icon="i-lucide-refresh-cw"
        :label="$t('INTEGRATION_SETTINGS.PLANE.RESYNC')"
        @click="resyncWorkItem"
      />
      <Button
        xs
        ghost
        slate
        icon="i-lucide-unlink"
        :label="$t('INTEGRATION_SETTINGS.PLANE.UNLINK')"
        @click="unlinkWorkItem"
      />
    </div>
  </div>
</template>
