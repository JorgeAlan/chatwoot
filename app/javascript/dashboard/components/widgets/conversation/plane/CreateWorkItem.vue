<script setup>
import { computed, onMounted, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import PlaneAPI from 'dashboard/api/integrations/plane';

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

const isSubmitting = ref(false);
const isFetchingProjects = ref(false);
const projects = ref([]);

const formState = reactive({
  projectId: '',
  title: '',
  description: '',
});

const suggestedTitle = computed(() => {
  const name = props.conversation?.meta?.sender?.name || 'Customer';
  return t('INTEGRATION_SETTINGS.PLANE.CREATE.DEFAULT_TITLE', {
    conversationId: props.conversationId,
    name,
  });
});

const isSubmitDisabled = computed(() => {
  return !formState.projectId || !formState.title || isSubmitting.value;
});

const onClose = () => emit('close');

const fetchProjects = async () => {
  try {
    isFetchingProjects.value = true;
    const response = await PlaneAPI.getProjects();
    projects.value = response.data || [];
    if (!formState.projectId && projects.value.length > 0) {
      formState.projectId = projects.value[0].id;
    }
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.CREATE.LOADING_PROJECTS_ERROR'));
  } finally {
    isFetchingProjects.value = false;
  }
};

const createWorkItem = async () => {
  try {
    isSubmitting.value = true;
    await PlaneAPI.createWorkItem({
      conversation_id: props.conversationId,
      project_id: formState.projectId,
      title: formState.title,
      description_override: formState.description || undefined,
    });
    useAlert(t('INTEGRATION_SETTINGS.PLANE.CREATE.SUCCESS'));
    emit('success');
    onClose();
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.CREATE.ERROR'));
  } finally {
    isSubmitting.value = false;
  }
};

onMounted(() => {
  formState.title = suggestedTitle.value;
  fetchProjects();
});
</script>

<template>
  <div class="flex flex-col gap-4">
    <label class="text-sm font-medium text-n-slate-12">
      {{ $t('INTEGRATION_SETTINGS.PLANE.CREATE.PROJECT') }}
      <select
        v-model="formState.projectId"
        class="w-full p-2 mt-1 text-sm border rounded-xl border-n-weak bg-n-background"
        :disabled="isFetchingProjects"
      >
        <option value="" disabled>
          {{ $t('INTEGRATION_SETTINGS.PLANE.CREATE.SELECT_PROJECT') }}
        </option>
        <option
          v-for="project in projects"
          :key="project.id"
          :value="project.id"
        >
          {{ project.name }}
        </option>
      </select>
    </label>

    <woot-input
      v-model="formState.title"
      :label="$t('INTEGRATION_SETTINGS.PLANE.CREATE.TITLE')"
      :placeholder="$t('INTEGRATION_SETTINGS.PLANE.CREATE.TITLE_PLACEHOLDER')"
    />

    <label class="text-sm font-medium text-n-slate-12">
      {{ $t('INTEGRATION_SETTINGS.PLANE.CREATE.DESCRIPTION') }}
      <textarea
        v-model="formState.description"
        rows="4"
        class="w-full p-2 mt-1 text-sm border rounded-xl border-n-weak bg-n-background"
        :placeholder="
          $t('INTEGRATION_SETTINGS.PLANE.CREATE.DESCRIPTION_PLACEHOLDER')
        "
      />
    </label>

    <div class="flex items-center justify-end gap-2 mt-2">
      <Button
        faded
        slate
        :label="$t('INTEGRATION_SETTINGS.PLANE.CANCEL')"
        @click.prevent="onClose"
      />
      <Button
        :label="$t('INTEGRATION_SETTINGS.PLANE.CREATE.BUTTON')"
        :disabled="isSubmitDisabled"
        :is-loading="isSubmitting"
        @click.prevent="createWorkItem"
      />
    </div>
  </div>
</template>
