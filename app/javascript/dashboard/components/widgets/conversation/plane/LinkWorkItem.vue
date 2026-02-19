<script setup>
import { onMounted, reactive, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import PlaneAPI from 'dashboard/api/integrations/plane';

const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const emit = defineEmits(['close', 'success']);
const { t } = useI18n();

const isSearching = ref(false);
const isLinking = ref(false);
const isFetchingProjects = ref(false);
const projects = ref([]);
const searchResults = ref([]);

const formState = reactive({
  projectId: '',
  query: '',
  selectedWorkItemId: '',
});

const onClose = () => emit('close');

const fetchProjects = async () => {
  try {
    isFetchingProjects.value = true;
    const response = await PlaneAPI.getProjects();
    projects.value = response.data || [];
    if (projects.value.length > 0) {
      formState.projectId = projects.value[0].id;
    }
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.LINK.LOADING_PROJECTS_ERROR'));
  } finally {
    isFetchingProjects.value = false;
  }
};

const searchItems = async () => {
  if (!formState.projectId || !formState.query) return;
  try {
    isSearching.value = true;
    const response = await PlaneAPI.searchWorkItems(
      formState.projectId,
      formState.query
    );
    searchResults.value = response.data || [];
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.LINK.SEARCH_ERROR'));
  } finally {
    isSearching.value = false;
  }
};

const linkWorkItem = async () => {
  if (!formState.projectId || !formState.selectedWorkItemId) return;
  try {
    isLinking.value = true;
    await PlaneAPI.linkWorkItem({
      conversation_id: props.conversationId,
      project_id: formState.projectId,
      work_item_id: formState.selectedWorkItemId,
    });
    useAlert(t('INTEGRATION_SETTINGS.PLANE.LINK.SUCCESS'));
    emit('success');
    onClose();
  } catch (_error) {
    useAlert(t('INTEGRATION_SETTINGS.PLANE.LINK.ERROR'));
  } finally {
    isLinking.value = false;
  }
};

onMounted(fetchProjects);
</script>

<template>
  <div class="flex flex-col gap-4">
    <label class="text-sm font-medium text-n-slate-12">
      {{ $t('INTEGRATION_SETTINGS.PLANE.LINK.PROJECT') }}
      <select
        v-model="formState.projectId"
        class="w-full p-2 mt-1 text-sm border rounded-xl border-n-weak bg-n-background"
        :disabled="isFetchingProjects"
      >
        <option value="" disabled>
          {{ $t('INTEGRATION_SETTINGS.PLANE.LINK.SELECT_PROJECT') }}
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

    <div class="flex items-end gap-2">
      <woot-input
        v-model="formState.query"
        class="flex-1"
        :label="$t('INTEGRATION_SETTINGS.PLANE.LINK.SEARCH')"
        :placeholder="$t('INTEGRATION_SETTINGS.PLANE.LINK.SEARCH_PLACEHOLDER')"
      />
      <Button
        faded
        slate
        :label="$t('INTEGRATION_SETTINGS.PLANE.LINK.SEARCH_BUTTON')"
        :is-loading="isSearching"
        @click.prevent="searchItems"
      />
    </div>

    <div class="max-h-56 overflow-y-auto border rounded-xl border-n-weak">
      <label
        v-for="item in searchResults"
        :key="item.id"
        class="flex items-start gap-2 p-3 text-sm border-b last:border-b-0 border-n-weak"
      >
        <input
          v-model="formState.selectedWorkItemId"
          type="radio"
          :value="item.id"
          class="mt-1"
        />
        <div class="flex-1">
          <p class="font-medium text-n-slate-12">
            {{ item.identifier || item.id }} · {{ item.name }}
          </p>
          <p class="text-xs text-n-slate-11">
            {{ item.state_name || item.state_group || '-' }}
          </p>
        </div>
      </label>
      <p
        v-if="!isSearching && searchResults.length === 0"
        class="p-4 text-sm text-center text-n-slate-11"
      >
        {{ $t('INTEGRATION_SETTINGS.PLANE.LINK.EMPTY') }}
      </p>
    </div>

    <div class="flex items-center justify-end gap-2 mt-2">
      <Button
        faded
        slate
        :label="$t('INTEGRATION_SETTINGS.PLANE.CANCEL')"
        @click.prevent="onClose"
      />
      <Button
        :label="$t('INTEGRATION_SETTINGS.PLANE.LINK.BUTTON')"
        :is-loading="isLinking"
        :disabled="!formState.selectedWorkItemId"
        @click.prevent="linkWorkItem"
      />
    </div>
  </div>
</template>
