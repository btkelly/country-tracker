/**
 * Copyright 2026 Google LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     https://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/**
 * # Infrastructure Outputs (outputs.tf)
 *
 * Exposes deployment endpoints, Load Balancer IP/DNS records, and CLI helper values post-apply.
 */
output "artifact_registry_address" {
  description = "The Artifact Registry Docker URI to push/submit container images to"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.nextjs_repo.repository_id}"
}

output "cloud_run_runtime_service_account_email" {
  description = "The dedicated least-privilege runtime service account attached to Cloud Run"
  value       = google_service_account.cloud_run_runtime.email
}

output "cloud_run_internal_url" {
  description = "The internal Cloud Run URL (direct internet access blocked by INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER)"
  value       = google_cloud_run_v2_service.web_app.uri
}

output "load_balancer_ip" {
  description = "The global static IPv4 address of the External Application Load Balancer"
  value       = google_compute_global_address.lb_ip.address
}

output "load_balancer_url" {
  description = "The public entry URL served via the External Application Load Balancer, Cloud Armor WAF, and Cloud CDN"
  value       = local.enable_ssl ? "https://${local.ssl_domain}" : "http://${google_compute_global_address.lb_ip.address}"
}

output "custom_domain_dns_record" {
  description = "DNS configuration instructions for your domain"
  value       = var.custom_domain != "" ? "Create A records for ${join(" and ", local.ssl_domains)} -> ${google_compute_global_address.lb_ip.address}" : (var.enable_nip_io_ssl ? "Using automatic nip.io domain: https://${local.ssl_domain} (resolves to ${google_compute_global_address.lb_ip.address})" : "No SSL domain configured.")
}

output "firebase_restricted_api_key" {
  description = "The referrer-restricted Firebase Web API key (set as NEXT_PUBLIC_FIREBASE_API_KEY in .env when backend_type == 'firebase')"
  value       = local.is_firebase ? google_apikeys_key.firebase_web_key[0].key_string : "N/A (backend_type is not firebase)"
  sensitive   = true
}
