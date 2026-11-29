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
 * # Firebase Backend Infrastructure & Example Security Rules (firebase.tf)
 *
 * NOTE: This configuration is provided as part of a proof-of-concept (PoC)
 * project. Deployers are solely responsible for reviewing, testing, and
 * validating all security rules, IAM permissions, and settings for their own
 * environment.
 *
 * All resources in this file are strictly gated by `local.is_firebase` (`var.backend_type == "firebase"`).
 * When deploying with PocketBase or a custom backend, none of these resources are created.
 *
 * When `backend_type = "firebase"`, this file provisions and configures:
 * 1. Cloud Firestore `(default)` database with Point-in-Time Recovery (PITR) & Delete Protection
 * 2. Firestore Security Rules loaded directly from `../docs/firebase/firestore.rules`
 * 3. Firestore Composite Indexes for multi-field social graph queries
 * 4. Identity Platform / Firebase Auth configuration (authorized domains + disabling non-OAuth signups)
 * 5. A dedicated Browser API Key restricted by HTTP Referrer and least-privilege API targets
 */

# ==============================================================================
# 1. Firestore Native Database with PITR & Delete Protection
# ==============================================================================
resource "google_firestore_database" "default" {
  count                           = local.is_firebase ? 1 : 0
  project                         = var.project_id
  name                            = "(default)"
  location_id                     = var.region
  type                            = "FIRESTORE_NATIVE"
  point_in_time_recovery_enablement = "POINT_IN_TIME_RECOVERY_ENABLED"
  delete_protection_state         = "DELETE_PROTECTION_ENABLED"

  depends_on = [google_project_service.enabled_apis]
}

# ==============================================================================
# 2. Firestore Security Rules (from docs/firebase/firestore.rules)
# ==============================================================================
resource "google_firebaserules_ruleset" "firestore" {
  count   = local.is_firebase ? 1 : 0
  project = var.project_id

  source {
    files {
      name    = "firestore.rules"
      content = file("${path.module}/../docs/firebase/firestore.rules")
    }
  }

  depends_on = [google_firestore_database.default]
}

resource "google_firebaserules_release" "firestore" {
  count        = local.is_firebase ? 1 : 0
  name         = "cloud.firestore"
  ruleset_name = google_firebaserules_ruleset.firestore[0].name
  project      = var.project_id

  lifecycle {
    replace_triggered_by = [google_firebaserules_ruleset.firestore[0].id]
  }
}

# ==============================================================================
# 3. Firestore Composite Indexes
# ==============================================================================
resource "google_firestore_index" "friends_requester_status" {
  count      = local.is_firebase ? 1 : 0
  project    = var.project_id
  database   = google_firestore_database.default[0].name
  collection = "friends"

  fields {
    field_path = "requesterId"
    order      = "ASCENDING"
  }
  fields {
    field_path = "status"
    order      = "ASCENDING"
  }
  fields {
    field_path = "__name__"
    order      = "ASCENDING"
  }
}

resource "google_firestore_index" "friends_receiver_status" {
  count      = local.is_firebase ? 1 : 0
  project    = var.project_id
  database   = google_firestore_database.default[0].name
  collection = "friends"

  fields {
    field_path = "receiverId"
    order      = "ASCENDING"
  }
  fields {
    field_path = "status"
    order      = "ASCENDING"
  }
  fields {
    field_path = "__name__"
    order      = "ASCENDING"
  }
}

resource "google_firestore_index" "friends_requester_receiver" {
  count      = local.is_firebase ? 1 : 0
  project    = var.project_id
  database   = google_firestore_database.default[0].name
  collection = "friends"

  fields {
    field_path = "requesterId"
    order      = "ASCENDING"
  }
  fields {
    field_path = "receiverId"
    order      = "ASCENDING"
  }
  fields {
    field_path = "__name__"
    order      = "ASCENDING"
  }
}

# ==============================================================================
# 4. Firebase Auth / Identity Platform Lockdown
# ==============================================================================
resource "google_identity_platform_config" "auth_config" {
  count   = local.is_firebase ? 1 : 0
  project = var.project_id

  # Lock down sign-in methods: disable email/password, phone, and anonymous auth so only Google OAuth is permitted
  sign_in {
    allow_duplicate_emails = false

    anonymous {
      enabled = false
    }

    email {
      enabled           = false
      password_required = false
    }

    phone_number {
      enabled            = false
      test_phone_numbers = {}
    }
  }

  multi_tenant {
    allow_tenants = false
  }

  # Automatically whitelist the Load Balancer domain(s) alongside Firebase's default OAuth handler domains
  authorized_domains = distinct(compact([
    "localhost",
    "${var.project_id}.firebaseapp.com",
    "${var.project_id}.web.app",
    local.ssl_domain,
    local.www_domain
  ]))

  depends_on = [google_project_service.enabled_apis]
}

# ==============================================================================
# 5. Restricted Browser API Key for Firebase Web SDK
# ==============================================================================
resource "google_apikeys_key" "firebase_web_key" {
  count        = local.is_firebase ? 1 : 0
  name         = "${var.service_name}-firebase-web-key"
  display_name = "Country Tracker Restricted Firebase Web API Key"
  project      = var.project_id

  restrictions {
    browser_key_restrictions {
      allowed_referrers = distinct(compact([
        "http://localhost:3000/*",
        "https://${var.project_id}.firebaseapp.com/*",
        "https://${var.project_id}.web.app/*",
        local.ssl_domain != "" ? "https://${local.ssl_domain}/*" : "",
        local.ssl_domain != "" ? "https://*.${local.ssl_domain}/*" : ""
      ]))
    }

    api_targets {
      service = "identitytoolkit.googleapis.com"
    }
    api_targets {
      service = "securetoken.googleapis.com"
    }
    api_targets {
      service = "firestore.googleapis.com"
    }
    api_targets {
      service = "firebase.googleapis.com"
    }
    api_targets {
      service = "firebaseinstallations.googleapis.com"
    }
  }

  depends_on = [google_project_service.enabled_apis]
}

