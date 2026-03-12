;; HealthAI Analytics - Blockchain Healthcare Analytics Platform
;; Secure AI insights on patient healthcare data with privacy preservation

;; =====================================
;; CONSTANTS
;; =====================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PATIENT-NOT-FOUND (err u101))
(define-constant ERR-PROVIDER-NOT-FOUND (err u102))
(define-constant ERR-INVALID-DATA (err u103))
(define-constant ERR-ACCESS-DENIED (err u104))
(define-constant ERR-ANALYTICS-JOB-NOT-FOUND (err u105))
(define-constant ERR-SYSTEM-PAUSED (err u106))
(define-constant ERR-ALREADY-EXISTS (err u107))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u108))
(define-constant ERR-INVALID-ANALYTICS-TYPE (err u109))

;; System constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-DATA-LENGTH u500)
(define-constant MAX-PROVIDERS-PER-PATIENT u10)
(define-constant ANALYTICS-PROCESSING-TIME u144) ;; ~1 day in blocks

;; Analytics types
(define-constant ANALYTICS-RISK-ASSESSMENT u1)
(define-constant ANALYTICS-PATTERN-RECOGNITION u2)
(define-constant ANALYTICS-TREATMENT-EFFECTIVENESS u3)
(define-constant ANALYTICS-POPULATION-HEALTH u4)
(define-constant ANALYTICS-ANOMALY-DETECTION u5)

;; =====================================
;; DATA MAPS AND VARIABLES
;; =====================================

;; System state
(define-data-var contract-owner principal CONTRACT-OWNER)
(define-data-var system-paused bool false)
(define-data-var total-patients uint u0)
(define-data-var total-providers uint u0)
(define-data-var total-analytics-jobs uint u0)

;; Patient records storage
(define-map patients
  { patient-id: uint }
  {
    patient-address: principal,
    registration-date: uint,
    data-hash: (string-ascii 64),
    consent-status: bool,
    last-updated: uint,
    authorized-providers: (list 10 uint),
    total-records: uint,
    privacy-level: uint
  }
)

;; Healthcare provider registry
(define-map healthcare-providers
  { provider-id: uint }
  {
    provider-address: principal,
    license-number: (string-ascii 50),
    specialization: (string-ascii 100),
    registration-date: uint,
    verification-status: bool,
    access-level: uint,
    patients-count: uint,
    reputation-score: uint
  }
)

;; Health records for each patient
(define-map health-records
  { patient-id: uint, record-id: uint }
  {
    record-type: (string-ascii 50),
    encrypted-data: (string-ascii 500),
    provider-id: uint,
    timestamp: uint,
    severity-level: uint,
    data-integrity-hash: (string-ascii 64)
  }
)

;; Analytics jobs tracking
(define-map analytics-jobs
  { job-id: uint }
  {
    requester: principal,
    analytics-type: uint,
    patient-ids: (list 100 uint),
    status: uint, ;; 1=pending, 2=processing, 3=completed, 4=failed
    created-at: uint,
    completed-at: (optional uint),
    result-hash: (optional (string-ascii 64)),
    privacy-preserved: bool
  }
)

;; Access permissions and audit log
(define-map access-permissions
  { patient-id: uint, provider-id: uint }
  {
    granted: bool,
    granted-at: uint,
    expires-at: uint,
    access-level: uint, ;; 1=read, 2=write, 3=analytics
    granted-by: principal
  }
)

;; System audit trail
(define-map audit-log
  { log-id: uint }
  {
    action: (string-ascii 50),
    actor: principal,
    target-id: uint,
    timestamp: uint,
    details: (string-ascii 200)
  }
)

;; Analytics results storage
(define-map analytics-results
  { job-id: uint }
  {
    insights: (string-ascii 500),
    confidence-score: uint,
    risk-factors: (list 10 (string-ascii 50)),
    recommendations: (string-ascii 300),
    anonymized: bool,
    validation-status: uint
  }
)

;; Patient-provider relationship mapping
(define-map patient-provider-relationships
  { patient-id: uint, provider-id: uint }
  {
    relationship-type: (string-ascii 30),
    established-date: uint,
    last-interaction: uint,
    interaction-count: uint,
    trust-level: uint
  }
)

;; =====================================
;; PRIVATE FUNCTIONS
;; =====================================

;; Validate system is not paused
(define-private (assert-system-active)
  (begin
    (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
    (ok true)
  )
)

;; Verify contract owner
(define-private (assert-contract-owner)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (ok true)
  )
)

;; Generate next ID for entities
(define-private (get-next-patient-id)
  (let ((current-count (var-get total-patients)))
    (var-set total-patients (+ current-count u1))
    (+ current-count u1)
  )
)

(define-private (get-next-provider-id)
  (let ((current-count (var-get total-providers)))
    (var-set total-providers (+ current-count u1))
    (+ current-count u1)
  )
)

(define-private (get-next-job-id)
  (let ((current-count (var-get total-analytics-jobs)))
    (var-set total-analytics-jobs (+ current-count u1))
    (+ current-count u1)
  )
)

;; Validate analytics type
(define-private (is-valid-analytics-type (analytics-type uint))
  (and
    (>= analytics-type u1)
    (<= analytics-type u5)
  )
)

;; Check if provider has access to patient data
(define-private (has-access-permission (patient-id uint) (provider-id uint))
  (match (map-get? access-permissions { patient-id: patient-id, provider-id: provider-id })
    permission (and
      (get granted permission)
      (< stacks-block-height (get expires-at permission))
    )
    false
  )
)

;; Anonymize patient data for analytics
(define-private (anonymize-data-hash (data-hash (string-ascii 64)))
  ;; In a real implementation, this would apply anonymization techniques
  ;; For this example, we'll just append "_anon" to indicate anonymization
  (concat data-hash "_anon")
)

;; Validate data integrity
(define-private (validate-data-integrity (data (string-ascii 500)) (expected-hash (string-ascii 64)))
  ;; In practice, this would verify cryptographic hash
  ;; For simplicity, we'll check if both exist
  (and
    (> (len data) u0)
    (> (len expected-hash) u0)
  )
)

;; =====================================
;; READ-ONLY FUNCTIONS
;; =====================================

;; Get patient information (privacy-protected)
(define-read-only (get-patient-summary (patient-id uint) (requester principal))
  (match (map-get? patients { patient-id: patient-id })
    patient
    (let (
      (is-patient-owner (is-eq (get patient-address patient) requester))
      (provider-info (map-get? healthcare-providers { provider-id: u0 }))
    )
      (if (or is-patient-owner (has-access-permission patient-id u1))
        (ok {
          patient-id: patient-id,
          registration-date: (get registration-date patient),
          consent-status: (get consent-status patient),
          last-updated: (get last-updated patient),
          total-records: (get total-records patient),
          privacy-level: (get privacy-level patient)
        })
        ERR-ACCESS-DENIED
      )
    )
    ERR-PATIENT-NOT-FOUND
  )
)

;; Get provider information
(define-read-only (get-provider-info (provider-id uint))
  (match (map-get? healthcare-providers { provider-id: provider-id })
    provider
    (ok {
      provider-id: provider-id,
      license-number: (get license-number provider),
      specialization: (get specialization provider),
      verification-status: (get verification-status provider),
      access-level: (get access-level provider),
      patients-count: (get patients-count provider),
      reputation-score: (get reputation-score provider)
    })
    ERR-PROVIDER-NOT-FOUND
  )
)

;; Check analytics job status
(define-read-only (get-analytics-status (job-id uint))
  (match (map-get? analytics-jobs { job-id: job-id })
    job
    (ok {
      job-id: job-id,
      status: (get status job),
      analytics-type: (get analytics-type job),
      created-at: (get created-at job),
      completed-at: (get completed-at job),
      privacy-preserved: (get privacy-preserved job)
    })
    ERR-ANALYTICS-JOB-NOT-FOUND
  )
)

;; Verify access permission
(define-read-only (verify-access-permission (patient-id uint) (provider-id uint))
  (ok (has-access-permission patient-id provider-id))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-patients: (var-get total-patients),
    total-providers: (var-get total-providers),
    total-analytics-jobs: (var-get total-analytics-jobs),
    system-paused: (var-get system-paused)
  })
)

;; =====================================
;; PUBLIC FUNCTIONS
;; =====================================

;; Register a new patient in the system
(define-public (register-patient (data-hash (string-ascii 64)) (privacy-level uint))
  (begin
    (try! (assert-system-active))
    (asserts! (> (len data-hash) u0) ERR-INVALID-DATA)
    (asserts! (and (>= privacy-level u1) (<= privacy-level u3)) ERR-INVALID-DATA)
    
    (let (
      (patient-id (get-next-patient-id))
      (current-block stacks-block-height)
    )
      (asserts! (is-none (map-get? patients { patient-id: patient-id })) ERR-ALREADY-EXISTS)
      
      (map-set patients
        { patient-id: patient-id }
        {
          patient-address: tx-sender,
          registration-date: current-block,
          data-hash: data-hash,
          consent-status: true,
          last-updated: current-block,
          authorized-providers: (list),
          total-records: u0,
          privacy-level: privacy-level
        }
      )
      
      ;; Log the registration
      (map-set audit-log
        { log-id: current-block }
        {
          action: "patient-registered",
          actor: tx-sender,
          target-id: patient-id,
          timestamp: current-block,
          details: "New patient registered in system"
        }
      )
      
      (ok patient-id)
    )
  )
)

;; Register a healthcare provider
(define-public (register-provider (license-number (string-ascii 50)) (specialization (string-ascii 100)))
  (begin
    (try! (assert-system-active))
    (asserts! (> (len license-number) u0) ERR-INVALID-DATA)
    (asserts! (> (len specialization) u0) ERR-INVALID-DATA)
    
    (let (
      (provider-id (get-next-provider-id))
      (current-block stacks-block-height)
    )
      (map-set healthcare-providers
        { provider-id: provider-id }
        {
          provider-address: tx-sender,
          license-number: license-number,
          specialization: specialization,
          registration-date: current-block,
          verification-status: false, ;; Requires admin verification
          access-level: u1, ;; Basic access level
          patients-count: u0,
          reputation-score: u100 ;; Starting reputation
        }
      )
      
      ;; Log the registration
      (map-set audit-log
        { log-id: (+ current-block u1) }
        {
          action: "provider-registered",
          actor: tx-sender,
          target-id: provider-id,
          timestamp: current-block,
          details: (concat "Provider registered: " specialization)
        }
      )
      
      (ok provider-id)
    )
  )
)

;; Add health record for a patient
(define-public (add-health-record
  (patient-id uint)
  (record-type (string-ascii 50))
  (encrypted-data (string-ascii 500))
  (severity-level uint)
  (data-integrity-hash (string-ascii 64))
)
  (begin
    (try! (assert-system-active))
    (asserts! (> (len record-type) u0) ERR-INVALID-DATA)
    (asserts! (> (len encrypted-data) u0) ERR-INVALID-DATA)
    (asserts! (and (>= severity-level u1) (<= severity-level u5)) ERR-INVALID-DATA)
    (asserts! (validate-data-integrity encrypted-data data-integrity-hash) ERR-INVALID-DATA)
    
    ;; Verify patient exists and caller has permission
    (match (map-get? patients { patient-id: patient-id })
      patient
      (let (
        (is-patient (is-eq tx-sender (get patient-address patient)))
        (current-block stacks-block-height)
        (new-record-id (+ (get total-records patient) u1))
      )
        (asserts! is-patient ERR-ACCESS-DENIED)
        
        ;; Add the health record
        (map-set health-records
          { patient-id: patient-id, record-id: new-record-id }
          {
            record-type: record-type,
            encrypted-data: encrypted-data,
            provider-id: u0, ;; Self-reported by patient
            timestamp: current-block,
            severity-level: severity-level,
            data-integrity-hash: data-integrity-hash
          }
        )
        
        ;; Update patient record count
        (map-set patients
          { patient-id: patient-id }
          (merge patient {
            total-records: new-record-id,
            last-updated: current-block
          })
        )
        
        ;; Log the action
        (map-set audit-log
          { log-id: (+ current-block u2) }
          {
            action: "health-record-added",
            actor: tx-sender,
            target-id: patient-id,
            timestamp: current-block,
            details: (concat "Record type: " record-type)
          }
        )
        
        (ok new-record-id)
      )
      ERR-PATIENT-NOT-FOUND
    )
  )
)

;; Grant data access to healthcare provider
(define-public (grant-data-access
  (patient-id uint)
  (provider-id uint)
  (access-level uint)
  (duration uint)
)
  (begin
    (try! (assert-system-active))
    (asserts! (and (>= access-level u1) (<= access-level u3)) ERR-INVALID-DATA)
    (asserts! (> duration u0) ERR-INVALID-DATA)
    
    ;; Verify patient exists and caller is patient
    (match (map-get? patients { patient-id: patient-id })
      patient
      (begin
        (asserts! (is-eq tx-sender (get patient-address patient)) ERR-ACCESS-DENIED)
        
        ;; Verify provider exists
        (match (map-get? healthcare-providers { provider-id: provider-id })
          provider
          (let (
            (current-block stacks-block-height)
            (expires-at (+ current-block duration))
          )
            (map-set access-permissions
              { patient-id: patient-id, provider-id: provider-id }
              {
                granted: true,
                granted-at: current-block,
                expires-at: expires-at,
                access-level: access-level,
                granted-by: tx-sender
              }
            )
            
            ;; Log the access grant
            (map-set audit-log
              { log-id: (+ current-block u3) }
              {
                action: "access-granted",
                actor: tx-sender,
                target-id: patient-id,
                timestamp: current-block,
                details: "Data access granted to provider"
              }
            )
            
            (ok true)
          )
          ERR-PROVIDER-NOT-FOUND
        )
      )
      ERR-PATIENT-NOT-FOUND
    )
  )
)

;; Request AI analytics on patient data
(define-public (request-analytics
  (analytics-type uint)
  (patient-ids (list 100 uint))
)
  (begin
    (try! (assert-system-active))
    (asserts! (is-valid-analytics-type analytics-type) ERR-INVALID-ANALYTICS-TYPE)
    (asserts! (> (len patient-ids) u0) ERR-INVALID-DATA)
    
    (let (
      (job-id (get-next-job-id))
      (current-block stacks-block-height)
    )
      ;; Create analytics job
      (map-set analytics-jobs
        { job-id: job-id }
        {
          requester: tx-sender,
          analytics-type: analytics-type,
          patient-ids: patient-ids,
          status: u1, ;; Pending
          created-at: current-block,
          completed-at: none,
          result-hash: none,
          privacy-preserved: true
        }
      )
      
      ;; Log the analytics request
      (map-set audit-log
        { log-id: (+ current-block u4) }
        {
          action: "analytics-requested",
          actor: tx-sender,
          target-id: job-id,
          timestamp: current-block,
          details: "AI analytics job created"
        }
      )
      
      (ok job-id)
    )
  )
)

;; Get analytics results (authorized users only)
(define-public (get-analytics-results (job-id uint))
  (begin
    (try! (assert-system-active))
    
    (match (map-get? analytics-jobs { job-id: job-id })
      job
      (begin
        ;; Verify requester is authorized
        (asserts! (is-eq tx-sender (get requester job)) ERR-ACCESS-DENIED)
        (asserts! (is-eq (get status job) u3) ERR-ANALYTICS-JOB-NOT-FOUND)
        
        (match (map-get? analytics-results { job-id: job-id })
          results
          (ok {
            job-id: job-id,
            insights: (get insights results),
            confidence-score: (get confidence-score results),
            risk-factors: (get risk-factors results),
            recommendations: (get recommendations results),
            anonymized: (get anonymized results),
            validation-status: (get validation-status results)
          })
          ERR-ANALYTICS-JOB-NOT-FOUND
        )
      )
      ERR-ANALYTICS-JOB-NOT-FOUND
    )
  )
)

;; =====================================
;; ADMINISTRATIVE FUNCTIONS
;; =====================================

;; Set new contract owner
(define-public (set-contract-owner (new-owner principal))
  (begin
    (try! (assert-contract-owner))
    (var-set contract-owner new-owner)
    (ok true)
  )
)

;; Emergency pause system
(define-public (emergency-pause)
  (begin
    (try! (assert-contract-owner))
    (var-set system-paused true)
    (ok true)
  )
)

;; Resume system operations
(define-public (resume-system)
  (begin
    (try! (assert-contract-owner))
    (var-set system-paused false)
    (ok true)
  )
)

;; Verify healthcare provider
(define-public (verify-provider (provider-id uint) (verified bool))
  (begin
    (try! (assert-contract-owner))
    
    (match (map-get? healthcare-providers { provider-id: provider-id })
      provider
      (begin
        (map-set healthcare-providers
          { provider-id: provider-id }
          (merge provider { verification-status: verified })
        )
        (ok true)
      )
      ERR-PROVIDER-NOT-FOUND
    )
  )
)

