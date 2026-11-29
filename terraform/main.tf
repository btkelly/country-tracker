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
 * # Core Infrastructure Definition (main.tf)
 *
 * NOTE: This configuration is provided as part of a proof-of-concept (PoC)
 * project. Deployers are solely responsible for reviewing, testing, and
 * validating all security rules, IAM permissions, and settings for their own
 * environment.
 *
 * Orchestrates the Google Cloud architecture for Country Tracker:
 * - Unlocks required Google Cloud APIs (and conditionally Firebase/Firestore APIs when backend_type == "firebase")
 * - Provisions a dedicated least-privilege Cloud Run Runtime Service Account
 * - Deploys the Cloud Run service locked down exclusively to Internal & Cloud Load Balancing ingress
 * - Provisions a Global External Application Load Balancer (Serverless NEG + Backend Service)
 * - Enables Cloud CDN edge caching and attaches a Cloud Armor WAF & rate-limiting policy
 * - Provisions an Artifact Registry repository for local Docker or Cloud Build container submissions
 */
terraform {
  backend "gcs" {}

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.25.0"
    }
  }
}

provider "google" {
  project               = var.project_id
  region                = var.region
  user_project_override = true
  billing_project       = var.project_id
}

locals {
  is_firebase = var.backend_type == "firebase"

  core_apis = [
    "compute.googleapis.com",
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "cloudresourcemanager.googleapis.com"
  ]

  firebase_apis = local.is_firebase ? [
    "firestore.googleapis.com",
    "firebase.googleapis.com",
    "firebaserules.googleapis.com",
    "identitytoolkit.googleapis.com",
    "apikeys.googleapis.com"
  ] : []

  apis = concat(local.core_apis, local.firebase_apis)

  enable_ssl  = var.custom_domain != "" || var.enable_nip_io_ssl
  ssl_domain  = var.custom_domain != "" ? var.custom_domain : (var.enable_nip_io_ssl ? "${google_compute_global_address.lb_ip.address}.nip.io" : "")
  www_domain  = var.custom_domain != "" && var.include_www_domain && !startswith(var.custom_domain, "www.") ? "www.${var.custom_domain}" : ""
  ssl_domains = compact([local.ssl_domain, local.www_domain])
}

resource "google_project_service" "enabled_apis" {
  for_each           = toset(local.apis)
  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

# ==============================================================================
# 1. Dedicated Least-Privilege Cloud Run Runtime Service Account
# ==============================================================================
resource "google_service_account" "cloud_run_runtime" {
  account_id   = var.runtime_sa_name
  display_name = "Country Tracker Cloud Run Runtime Service Account"
  description  = "Least-privilege runtime identity for the Country Tracker Cloud Run service"
  project      = var.project_id
  depends_on   = [google_project_service.enabled_apis]
}

# Grant Firestore & Firebase Auth viewer permissions ONLY when using the Firebase backend
resource "google_project_iam_member" "runtime_datastore_user" {
  count   = local.is_firebase ? 1 : 0
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.cloud_run_runtime.email}"
}

resource "google_project_iam_member" "runtime_firebase_auth_viewer" {
  count   = local.is_firebase ? 1 : 0
  project = var.project_id
  role    = "roles/firebaseauth.viewer"
  member  = "serviceAccount:${google_service_account.cloud_run_runtime.email}"
}

# ==============================================================================
# 2. Cloud Run Service (Locked Down to Load Balancer Ingress Only)
# ==============================================================================
resource "google_cloud_run_v2_service" "web_app" {
  name                = var.service_name
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
  deletion_protection = false

  /**
   * CRITICAL LIFECYCLE BYPASS:
   * Ignore metadata drifts on the container `image` and `env` layers so local `gcloud run deploy`
   * or `gcloud builds submit` workflows can update revisions without conflicting with Terraform state.
   */
  lifecycle {
    ignore_changes = [
      client,
      client_version,
      template[0].containers[0].image,
      template[0].containers[0].env
    ]
  }

  template {
    service_account = google_service_account.cloud_run_runtime.email

    scaling {
      min_instance_count = var.cloud_run_min_instances
      max_instance_count = var.cloud_run_max_instances
    }

    containers {
      # Initial placeholder image; overridden on first application deployment
      image = "us-docker.pkg.dev/cloudrun/container/hello"

      resources {
        cpu_idle          = true
        startup_cpu_boost = true
      }
    }
  }

  depends_on = [
    google_project_service.enabled_apis,
    google_project_iam_member.runtime_datastore_user,
    google_project_iam_member.runtime_firebase_auth_viewer
  ]
}

# Allow the External Application Load Balancer to invoke Cloud Run.
# Direct access to *.run.app from the internet remains blocked by ingress = INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER.
resource "google_cloud_run_v2_service_iam_member" "public_access" {
  name     = google_cloud_run_v2_service.web_app.name
  location = google_cloud_run_v2_service.web_app.location
  project  = google_cloud_run_v2_service.web_app.project
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# ==============================================================================
# 3. Cloud Armor WAF & Rate-Limiting Security Policy
# ==============================================================================
resource "google_compute_security_policy" "waf_policy" {
  name        = "${var.service_name}-waf-policy"
  description = "Cloud Armor WAF policy enforcing IP rate limiting and OWASP Top 10 CRS protections"
  project     = var.project_id
  depends_on  = [google_project_service.enabled_apis]

  # Priority 100: Per-IP Rate Limiting to prevent DDoS, scraping, and runaway serverless billing
  rule {
    action   = "throttle"
    priority = 100
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    rate_limit_options {
      conform_action = "allow"
      exceed_action  = "deny(429)"
      enforce_on_key = "IP"
      rate_limit_threshold {
        count        = var.rate_limit_requests_per_minute
        interval_sec = 60
      }
    }
    description = "Rate limit requests per client IP (${var.rate_limit_requests_per_minute} req/min)"
  }

  # Priority 1000: SQL Injection Protection
  rule {
    action   = "deny(403)"
    priority = 1000
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('sqli-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block SQL Injection (SQLi)"
  }

  # Priority 1001: Cross-Site Scripting (XSS) Protection
  rule {
    action   = "deny(403)"
    priority = 1001
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('xss-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Cross-Site Scripting (XSS)"
  }

  # Priority 1002: Local File Inclusion (LFI) Protection
  rule {
    action   = "deny(403)"
    priority = 1002
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('lfi-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Local File Inclusion (LFI)"
  }

  # Priority 1003: Remote File Inclusion (RFI) Protection
  rule {
    action   = "deny(403)"
    priority = 1003
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('rfi-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Remote File Inclusion (RFI)"
  }

  # Priority 1004: Remote Code Execution (RCE) Protection
  rule {
    action   = "deny(403)"
    priority = 1004
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('rce-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Remote Code Execution (RCE)"
  }

  # Priority 1005: HTTP Method Enforcement
  rule {
    action   = "deny(403)"
    priority = 1005
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('methodenforcement-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: HTTP Method Enforcement"
  }

  # Priority 1006: Automated Scanner Detection
  rule {
    action   = "deny(403)"
    priority = 1006
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('scannerdetection-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Automated Vulnerability Scanners"
  }

  # Priority 1007: Protocol Attack Protection (HTTP Splitting / Smuggling)
  rule {
    action   = "deny(403)"
    priority = 1007
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('protocolattack-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block HTTP Protocol Attacks"
  }

  # Priority 1008: Session Fixation Protection
  rule {
    action   = "deny(403)"
    priority = 1008
    match {
      expr {
        expression = "evaluatePreconfiguredWaf('sessionfixation-v33-stable', {'sensitivity': 1})"
      }
    }
    description = "OWASP CRS: Block Session Fixation Attempts"
  }

  # Default Rule: Allow legitimate traffic
  rule {
    action   = "allow"
    priority = 2147483647
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Default allow rule"
  }
}

# ==============================================================================
# 4. External Application Load Balancer, Serverless NEG & Cloud CDN
# ==============================================================================
resource "google_compute_global_address" "lb_ip" {
  name         = "${var.service_name}-lb-ip"
  description  = "Global static anycast IPv4 address for the Country Tracker Load Balancer"
  address_type = "EXTERNAL"
  ip_version   = "IPV4"
  project      = var.project_id
  depends_on   = [google_project_service.enabled_apis]
}

resource "google_compute_region_network_endpoint_group" "cloud_run_neg" {
  name                  = "${var.service_name}-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = google_cloud_run_v2_service.web_app.name
  }
}

resource "google_compute_backend_service" "web_backend" {
  name                  = "${var.service_name}-backend"
  description           = "Global Backend Service fronting Cloud Run with Cloud Armor WAF and Cloud CDN"
  protocol              = "HTTPS"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  enable_cdn            = true
  security_policy       = google_compute_security_policy.waf_policy.id
  project               = var.project_id

  custom_response_headers = [
    "X-Cache-Status: {cdn_cache_status}"
  ]

  backend {
    group = google_compute_region_network_endpoint_group.cloud_run_neg.id
  }

  cdn_policy {
    cache_mode        = "CACHE_ALL_STATIC"
    default_ttl       = 3600
    client_ttl        = 3600
    max_ttl           = 31536000
    negative_caching  = true
    serve_while_stale = 86400

    cache_key_policy {
      include_host         = true
      include_protocol     = true
      include_query_string = true
    }
  }

  log_config {
    enable      = true
    sample_rate = 1.0
  }
}

resource "google_compute_url_map" "default" {
  name            = "${var.service_name}-url-map"
  default_service = google_compute_backend_service.web_backend.id
  project         = var.project_id

  dynamic "host_rule" {
    for_each = local.www_domain != "" ? [local.www_domain] : []
    content {
      hosts        = [host_rule.value]
      path_matcher = "www-redirect"
    }
  }

  dynamic "path_matcher" {
    for_each = local.www_domain != "" ? [local.ssl_domain] : []
    content {
      name = "www-redirect"
      default_url_redirect {
        host_redirect          = path_matcher.value
        https_redirect         = true
        redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
        strip_query            = false
      }
    }
  }
}

# Managed SSL Certificate (uses custom_domain + optional www.<custom_domain>, or <LB_IP>.nip.io when enable_nip_io_ssl is true)
# Includes a deterministic hash of the domain list in the name so create_before_destroy can rotate
# the immutable GCP managed certificate cleanly without name collisions when domains change.
resource "google_compute_managed_ssl_certificate" "lb_cert" {
  count   = local.enable_ssl ? 1 : 0
  name    = "${var.service_name}-ssl-cert-${substr(sha256(join(",", local.ssl_domains)), 0, 8)}"
  project = var.project_id

  lifecycle {
    create_before_destroy = true
  }

  managed {
    domains = local.ssl_domains
  }
}

resource "google_compute_target_https_proxy" "https_proxy" {
  count            = local.enable_ssl ? 1 : 0
  name             = "${var.service_name}-https-proxy"
  url_map          = google_compute_url_map.default.id
  ssl_certificates = [google_compute_managed_ssl_certificate.lb_cert[0].id]
  project          = var.project_id
}

resource "google_compute_global_forwarding_rule" "https_forwarding_rule" {
  count                 = local.enable_ssl ? 1 : 0
  name                  = "${var.service_name}-https-rule"
  target                = google_compute_target_https_proxy.https_proxy[0].id
  port_range            = "443"
  ip_protocol           = "TCP"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.lb_ip.id
  project               = var.project_id
}

# HTTP-to-HTTPS Redirect URL Map (active when SSL is enabled)
resource "google_compute_url_map" "http_redirect" {
  count   = local.enable_ssl ? 1 : 0
  name    = "${var.service_name}-http-redirect"
  project = var.project_id

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }

  depends_on = [google_project_service.enabled_apis]
}

resource "google_compute_target_http_proxy" "http_proxy" {
  name    = "${var.service_name}-http-proxy"
  url_map = local.enable_ssl ? google_compute_url_map.http_redirect[0].id : google_compute_url_map.default.id
  project = var.project_id
}

resource "google_compute_global_forwarding_rule" "http_forwarding_rule" {
  name                  = "${var.service_name}-http-rule"
  target                = google_compute_target_http_proxy.http_proxy.id
  port_range            = "80"
  ip_protocol           = "TCP"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.lb_ip.id
  project               = var.project_id
}

# ==============================================================================
# 5. Artifact Registry for Container Builds
# ==============================================================================
resource "google_artifact_registry_repository" "nextjs_repo" {
  location      = var.region
  repository_id = var.repository_id
  description   = "Docker repository for Country Tracker Next.js Container"
  format        = "DOCKER"
  depends_on    = [google_project_service.enabled_apis]
}
