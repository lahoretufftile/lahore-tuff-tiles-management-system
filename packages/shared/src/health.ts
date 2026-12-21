export interface HealthResponse {
  status: 'ok';
  service: string;
  /** ISO 8601 timestamp. */
  time: string;
}
