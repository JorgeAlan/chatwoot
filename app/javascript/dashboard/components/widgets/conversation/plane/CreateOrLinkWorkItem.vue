<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import CreateWorkItem from './CreateWorkItem.vue';
import LinkWorkItem from './LinkWorkItem.vue';

const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
  conversation: {
    type: Object,
    required: true,
  },
});

const emit = defineEmits(['close', 'success']);
const { t } = useI18n();

const selectedTabIndex = ref(0);

const tabs = ref([
  {
    key: 0,
    name: t('INTEGRATION_SETTINGS.PLANE.CREATE.TAB'),
  },
  {
    key: 1,
    name: t('INTEGRATION_SETTINGS.PLANE.LINK.TAB'),
  },
]);

const onClose = () => emit('close');
const onSuccess = () => emit('success');
</script>

<template>
  <div class="flex flex-col h-auto overflow-auto">
    <woot-modal-header
      :header-title="$t('INTEGRATION_SETTINGS.PLANE.MODAL.TITLE')"
      :header-content="$t('INTEGRATION_SETTINGS.PLANE.MODAL.DESCRIPTION')"
    />

    <div class="flex flex-col px-8 pb-4 mt-1">
      <woot-tabs
        class="ltr:[&>ul]:pl-0 rtl:[&>ul]:pr-0 h-10"
        :index="selectedTabIndex"
        @change="index => (selectedTabIndex = index)"
      >
        <woot-tabs-item
          v-for="(tab, index) in tabs"
          :key="tab.key"
          :index="index"
          :name="tab.name"
          :show-badge="false"
          is-compact
        />
      </woot-tabs>
    </div>

    <div class="flex flex-col px-8 pb-4">
      <CreateWorkItem
        v-if="selectedTabIndex === 0"
        :conversation-id="conversationId"
        :conversation="conversation"
        @close="onClose"
        @success="onSuccess"
      />
      <LinkWorkItem
        v-else
        :conversation-id="conversationId"
        @close="onClose"
        @success="onSuccess"
      />
    </div>
  </div>
</template>
