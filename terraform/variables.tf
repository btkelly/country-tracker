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
 * # Variable Manifest (variables.tf)
 *
 * Defines the parameterized inputs required by main.tf, allowing developers to deploy
 * Country Tracker with PocketBase, Firebase, or a custom backend.
 */
variable "project_id" {
  description = "The Google Cloud Project ID"
  type        = string
}

variable "region" {
  description = "The GCP region to deploy regional resources (Cloud Run, Artifact Registry, Serverless NEG)"
  type        = string
  default     = "us-central1"
}

variable "backend_type" {
  description = "The application backend type ('pocketbase', 'firebase', or 'custom'). Firebase APIs and Firestore/Auth IAM bindings are only provisioned when set to 'firebase'."
  type        = string
  default     = "pocketbase"
}

variable "repository_id" {
  description = "The name of the Artifact Registry Docker repository"
  type        = string
  default     = "country-tracker-repo"
}

variable "runtime_sa_name" {
  description = "The ID designation of the dedicated least-privilege Service Account running the Cloud Run container"
  type        = string
  default     = "country-tracker-run-sa"
}

variable "service_name" {
  description = "The name of the Cloud Run service to provision"
  type        = string
  default     = "country-tracker-web"
}

variable "custom_domain" {
  description = "Optional custom domain to attach to the Global External Load Balancer with a Google-Managed SSL certificate (e.g., country-tracker.com). Leave empty to use nip.io or raw IP."
  type        = string
  default     = ""
}

variable "include_www_domain" {
  description = "When custom_domain is set (and does not already start with www.), also include www.<custom_domain> on the Google-Managed SSL certificate and 301-redirect it to the apex domain."
  type        = bool
  default     = true
}

variable "enable_nip_io_ssl" {
  description = "When custom_domain is empty, automatically provision a Google-Managed SSL certificate for <LOAD_BALANCER_IP>.nip.io so HTTPS works out of the box without a custom domain."
  type        = bool
  default     = true
}

variable "rate_limit_requests_per_minute" {
  description = "Maximum requests per minute per client IP address allowed by Cloud Armor before throttling with HTTP 429"
  type        = number
  default     = 120
}

variable "cloud_run_min_instances" {
  description = "Minimum number of Cloud Run container instances to keep warm"
  type        = number
  default     = 0
}

variable "cloud_run_max_instances" {
  description = "Maximum number of Cloud Run container instances allowed to scale up concurrently"
  type        = number
  default     = 10
}
