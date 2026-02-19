/* global axios */

import ApiClient from '../ApiClient';

class PlaneAPI extends ApiClient {
  constructor() {
    super('integrations/plane', { accountScoped: true });
  }

  getConfig() {
    return axios.get(this.url);
  }

  saveConfig(data) {
    return axios.post(this.url, data);
  }

  deleteConfig() {
    return axios.delete(this.url);
  }

  getProjects() {
    return axios.get(`${this.url}/projects`);
  }

  getStates(projectId) {
    return axios.get(`${this.url}/projects/${projectId}/states`);
  }

  searchWorkItems(projectId, query) {
    return axios.get(`${this.url}/projects/${projectId}/work_items/search?q=${encodeURIComponent(query)}`);
  }

  getLinkedWorkItem(conversationId) {
    return axios.get(`${this.url}/linked_work_item?conversation_id=${conversationId}`);
  }

  createWorkItem(data) {
    return axios.post(`${this.url}/create_work_item`, data);
  }

  linkWorkItem(data) {
    return axios.post(`${this.url}/link_work_item`, data);
  }

  unlinkWorkItem(conversationId) {
    return axios.delete(`${this.url}/unlink_work_item`, {
      params: { conversation_id: conversationId },
    });
  }
}

export default new PlaneAPI();
