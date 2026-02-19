<script setup>
import { onMounted, reactive, ref } from 'vue';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import PlaneAPI from 'dashboard/api/integrations/plane';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'shared/components/Spinner.vue';

const store = useStore();

const isLoading = ref(true);
const isSaving = ref(false);
const isDisconnecting = ref(false);

const formState = reactive({
  planeBaseUrl: '',
  workspaceSlug: '',
  apiKey: '',
  webhookSecret: '',
  defaultProjectId: '',
});

const configState = reactive({
  enabled: false,
  apiKeyConfigured: false,
  webhookSecretConfigured: false,
});

const loadConfig = async () => {
  try {
    isLoading.value = true;
    const response = await PlaneAPI.getConfig();
    const data = response.data || {};
    configState.enabled = !!data.enabled;
    configState.apiKeyConfigured = !!data.api_key_configured;
    configState.webhookSecretConfigured = !!data.webhook_secret_configured;
    formState.planeBaseUrl = data.plane_base_url || '';
    formState.workspaceSlug = data.workspace_slug || '';
    formState.defaultProjectId = data.default_project_id || '';
    formState.apiKey = '';
    formState.webhookSecret = '';
  } catch (_error) {
    useAlert('Unable to load Plane configuration');
  } finally {
    isLoading.value = false;
  }
};

const saveConfig = async () => {
  try {
    isSaving.value = true;
    await PlaneAPI.saveConfig({
      plane_base_url: formState.planeBaseUrl,
      workspace_slug: formState.workspaceSlug,
      api_key: formState.apiKey || undefined,
      webhook_secret: formState.webhookSecret || undefined,
      default_project_id: formState.defaultProjectId || undefined,
    });
    useAlert('Plane integration saved');
    await Promise.all([loadConfig(), store.dispatch('integrations/get')]);
  } catch (_error) {
    useAlert('Unable to save Plane integration');
  } finally {
    isSaving.value = false;
  }
};

const disconnect = async () => {
  try {
    isDisconnecting.value = true;
    await PlaneAPI.deleteConfig();
    useAlert('Plane integration disconnected');
    await Promise.all([loadConfig(), store.dispatch('integrations/get')]);
  } catch (_error) {
    useAlert('Unable to disconnect Plane integration');
  } finally {
    isDisconnecting.value = false;
  }
};

onMounted(async () => {
  await Promise.all([loadConfig(), store.dispatch('integrations/get')]);
});
</script>

<template>
  <div class="flex-grow flex-shrink p-4 overflow-auto max-w-6xl mx-auto">
    <div v-if="isLoading" class="flex items-center justify-center py-20">
      <Spinner size="" color-scheme="primary" />
    </div>

    <div
      v-else
      class="p-6 outline outline-n-container outline-1 bg-n-alpha-3 rounded-md shadow"
    >
      <div class="flex items-center gap-3 mb-6">
        <img
          :src="'/dashboard/images/integrations/plane.png'"
          class="w-10 h-10 rounded-md dark:hidden"
        />
        <img
          :src="'/dashboard/images/integrations/plane-dark.png'"
          class="hidden w-10 h-10 rounded-md dark:block"
        />
        <div>
          <h3 class="text-xl font-medium text-n-slate-12">
            {{ $t('INTEGRATION_SETTINGS.PLANE.SETTINGS.TITLE') }}
          </h3>
          <p class="text-sm text-n-slate-11">
            {{ $t('INTEGRATION_SETTINGS.PLANE.SETTINGS.DESCRIPTION') }}
          </p>
        </div>
      </div>

      <div class="grid grid-cols-1 gap-4 mb-4 md:grid-cols-2">
        <woot-input
          v-model="formState.planeBaseUrl"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.BASE_URL')"
          placeholder="https://api.plane.so"
        />
        <woot-input
          v-model="formState.workspaceSlug"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.WORKSPACE')"
          placeholder="workspace-slug"
        />
        <woot-input
          v-model="formState.apiKey"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.API_KEY')"
          type="password"
          :placeholder="
            configState.apiKeyConfigured
              ? $t('INTEGRATION_SETTINGS.PLANE.SETTINGS.KEEP_SECRET')
              : ''
          "
        />
        <woot-input
          v-model="formState.webhookSecret"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.WEBHOOK_SECRET')"
          type="password"
          :placeholder="
            configState.webhookSecretConfigured
              ? $t('INTEGRATION_SETTINGS.PLANE.SETTINGS.KEEP_SECRET')
              : ''
          "
        />
      </div>

      <woot-input
        v-model="formState.defaultProjectId"
        :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.DEFAULT_PROJECT')"
        class="mb-6"
      />

      <div class="flex items-center justify-end gap-2">
        <Button
          v-if="configState.enabled"
          faded
          ruby
          :is-loading="isDisconnecting"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.DISCONNECT')"
          @click="disconnect"
        />
        <Button
          :is-loading="isSaving"
          :label="$t('INTEGRATION_SETTINGS.PLANE.SETTINGS.SAVE')"
          @click="saveConfig"
        />
      </div>
    </div>
  </div>
</template>
