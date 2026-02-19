<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useAlert } from 'dashboard/composables';
import { useStoreGetters } from 'dashboard/composables/store';
import { useI18n } from 'vue-i18n';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';
import PlaneAPI from 'dashboard/api/integrations/plane';
import CreateOrLinkWorkItem from './CreateOrLinkWorkItem.vue';
import PlaneWorkItemCard from './PlaneWorkItemCard.vue';

const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const getters = useStoreGetters();
const { t } = useI18n();
const linkedWorkItem = ref(null);
const isLoading = ref(false);
const shouldShowModal = ref(false);

const conversation = computed(
  () => getters.getConversationById.value(props.conversationId) || {}
);

const hasLinkedWorkItem = computed(() => !!linkedWorkItem.value?.id);

const loadLinkedWorkItem = async () => {
  try {
    isLoading.value = true;
    const response = await PlaneAPI.getLinkedWorkItem(props.conversationId);
    linkedWorkItem.value = response.data || null;
  } catch (_error) {
    linkedWorkItem.value = null;
  } finally {
    isLoading.value = false;
  }
};

const unlinkWorkItem = async () => {
  try {
    await PlaneAPI.unlinkWorkItem(props.conversationId);
    useAlert(t('INTEGRATION_SETTINGS.PLANE.UNLINK_SUCCESS'));
    linkedWorkItem.value = null;
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.UNLINK_ERROR'));
  }
};

const onSuccess = async () => {
  await loadLinkedWorkItem();
};

const openModal = () => {
  shouldShowModal.value = true;
};

const closeModal = () => {
  shouldShowModal.value = false;
};

watch(
  () => props.conversationId,
  () => {
    loadLinkedWorkItem();
  }
);

onMounted(() => {
  loadLinkedWorkItem();
});
</script>

<template>
  <div>
    <div class="px-4 pt-3 pb-2">
      <NextButton
        ghost
        xs
        icon="i-lucide-plus"
        :label="$t('INTEGRATION_SETTINGS.PLANE.ADD_OR_LINK_BUTTON')"
        @click="openModal"
      />
    </div>

    <div v-if="isLoading" class="flex justify-center p-8">
      <Spinner />
    </div>

    <div v-else-if="!hasLinkedWorkItem" class="flex justify-center p-4">
      <p class="text-sm text-n-slate-11">
        {{ $t('INTEGRATION_SETTINGS.PLANE.NO_LINKED_WORK_ITEM') }}
      </p>
    </div>

    <div v-else class="px-4 pb-4">
      <PlaneWorkItemCard
        :work-item="linkedWorkItem"
        @unlink="unlinkWorkItem"
        @resync="loadLinkedWorkItem"
      />
    </div>

    <woot-modal
      v-model:show="shouldShowModal"
      :on-close="closeModal"
      :close-on-backdrop-click="false"
      class="!items-start [&>div]:!top-12 [&>div]:sticky"
    >
      <CreateOrLinkWorkItem
        :conversation-id="conversationId"
        :conversation="conversation"
        @close="closeModal"
        @success="onSuccess"
      />
    </woot-modal>
  </div>
</template>
