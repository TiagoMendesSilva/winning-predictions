import axios from 'axios';
import { getToken } from '../storage/token.storage';

const baseURL =
  process.env.EXPO_PUBLIC_API_URL ??
  (__DEV__ ? 'http://192.168.15.8:8080' : undefined);

if (!baseURL) {
  throw new Error('EXPO_PUBLIC_API_URL não configurada para produção');
}

export const api = axios.create({
  baseURL
});

// Interceptor: adiciona o token em toda requisição automaticamente
api.interceptors.request.use(async (config) => {
  const token = await getToken();
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});