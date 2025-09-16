;; Community Health Worker Network Smart Contract
;; Manages worker certification, patient outreach, health education delivery, and outcome measurement

;; Define constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-NOT-AUTHORIZED (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-INVALID-CERT (err u105))

;; Data variables
(define-data-var next-worker-id uint u1)
(define-data-var next-patient-id uint u1)
(define-data-var next-visit-id uint u1)
(define-data-var next-program-id uint u1)

;; Define data maps
;; Health program administrators
(define-map program-administrators
  { admin: principal }
  {
    name: (string-ascii 50),
    organization: (string-ascii 100),
    contact-info: (string-ascii 100),
    authorized: bool
  }
)

;; Community health workers
(define-map health-workers
  { worker-id: uint }
  {
    worker-principal: principal,
    name: (string-ascii 50),
    certification-level: (string-ascii 30),
    certification-date: uint,
    certification-expiry: uint,
    specializations: (string-ascii 200),
    assigned-region: (string-ascii 100),
    contact-info: (string-ascii 100),
    active: bool,
    total-patients-served: uint,
    total-visits-completed: uint
  }
)

;; Patient profiles
(define-map patient-profiles
  { patient-id: uint }
  {
    name: (string-ascii 50),
    age: uint,
    gender: (string-ascii 10),
    location: (string-ascii 100),
    contact-info: (string-ascii 100),
    medical-conditions: (string-ascii 300),
    assigned-worker: (optional uint),
    enrollment-date: uint,
    risk-level: (string-ascii 20),
    status: (string-ascii 20)
  }
)

;; Health visits/outreach
(define-map health-visits
  { visit-id: uint }
  {
    patient-id: uint,
    worker-id: uint,
    visit-date: uint,
    visit-type: (string-ascii 50),
    services-provided: (string-ascii 300),
    health-assessment: (string-ascii 400),
    follow-up-needed: bool,
    follow-up-date: (optional uint),
    outcome-status: (string-ascii 30),
    notes: (optional (string-ascii 300))
  }
)

;; Health education programs
(define-map education-programs
  { program-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 400),
    category: (string-ascii 50),
    target-audience: (string-ascii 100),
    delivery-method: (string-ascii 50),
    materials-needed: (string-ascii 200),
    duration-hours: uint,
    created-by: principal,
    active: bool
  }
)

;; Program participation tracking
(define-map program-participation
  { program-id: uint, participant-id: uint }
  {
    participant-type: (string-ascii 20),
    enrollment-date: uint,
    completion-status: (string-ascii 20),
    completion-date: (optional uint),
    feedback-score: (optional uint),
    certificate-issued: bool
  }
)

;; Health outcomes tracking
(define-map health-outcomes
  { patient-id: uint, outcome-date: uint }
  {
    measured-by: uint,
    outcome-type: (string-ascii 50),
    baseline-value: (string-ascii 50),
    current-value: (string-ascii 50),
    improvement-percent: uint,
    notes: (optional (string-ascii 200)),
    verified: bool
  }
)

;; Worker performance metrics
(define-map worker-metrics
  { worker-id: uint, period: uint }
  {
    patients-visited: uint,
    programs-delivered: uint,
    outcomes-achieved: uint,
    satisfaction-rating: uint,
    hours-worked: uint,
    performance-score: uint
  }
)

;; Public functions

;; Register program administrator (contract owner only)
(define-public (register-admin
    (admin principal)
    (name (string-ascii 50))
    (organization (string-ascii 100))
    (contact-info (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    
    (map-set program-administrators
      { admin: admin }
      {
        name: name,
        organization: organization,
        contact-info: contact-info,
        authorized: true
      }
    )
    (ok true)
  )
)

;; Certify health worker (administrators only)
(define-public (certify-health-worker
    (worker-principal principal)
    (name (string-ascii 50))
    (certification-level (string-ascii 30))
    (certification-expiry uint)
    (specializations (string-ascii 200))
    (assigned-region (string-ascii 100))
    (contact-info (string-ascii 100)))
  (let
    (
      (worker-id (var-get next-worker-id))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    
    (map-set health-workers
      { worker-id: worker-id }
      {
        worker-principal: worker-principal,
        name: name,
        certification-level: certification-level,
        certification-date: burn-block-height,
        certification-expiry: certification-expiry,
        specializations: specializations,
        assigned-region: assigned-region,
        contact-info: contact-info,
        active: true,
        total-patients-served: u0,
        total-visits-completed: u0
      }
    )
    
    (var-set next-worker-id (+ worker-id u1))
    (ok worker-id)
  )
)

;; Register patient (administrators only - simplified)
(define-public (register-patient
    (name (string-ascii 50))
    (age uint)
    (gender (string-ascii 10))
    (location (string-ascii 100))
    (contact-info (string-ascii 100))
    (medical-conditions (string-ascii 300))
    (risk-level (string-ascii 20)))
  (let
    (
      (patient-id (var-get next-patient-id))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    
    (map-set patient-profiles
      { patient-id: patient-id }
      {
        name: name,
        age: age,
        gender: gender,
        location: location,
        contact-info: contact-info,
        medical-conditions: medical-conditions,
        assigned-worker: none,
        enrollment-date: burn-block-height,
        risk-level: risk-level,
        status: "enrolled"
      }
    )
    
    (var-set next-patient-id (+ patient-id u1))
    (ok patient-id)
  )
)

;; Assign patient to worker (administrators only)
(define-public (assign-patient-to-worker (patient-id uint) (worker-id uint))
  (let
    (
      (patient (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
      (worker (unwrap! (map-get? health-workers { worker-id: worker-id }) ERR-NOT-FOUND))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    (asserts! (get active worker) ERR-INVALID-STATUS)
    (asserts! (is-eq (get status patient) "enrolled") ERR-INVALID-STATUS)
    
    (map-set patient-profiles
      { patient-id: patient-id }
      (merge patient { assigned-worker: (some worker-id), status: "assigned" })
    )
    
    ;; Update worker patient count
    (map-set health-workers
      { worker-id: worker-id }
      (merge worker { total-patients-served: (+ (get total-patients-served worker) u1) })
    )
    
    (ok true)
  )
)

;; Record health visit (administrators only - simplified)
(define-public (record-health-visit
    (patient-id uint)
    (worker-id uint)
    (visit-type (string-ascii 50))
    (services-provided (string-ascii 300))
    (health-assessment (string-ascii 400))
    (follow-up-needed bool)
    (follow-up-date (optional uint))
    (outcome-status (string-ascii 30)))
  (let
    (
      (visit-id (var-get next-visit-id))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
      (worker (unwrap! (map-get? health-workers { worker-id: worker-id }) ERR-NOT-FOUND))
      (patient (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    (asserts! (get active worker) ERR-INVALID-STATUS)
    
    (map-set health-visits
      { visit-id: visit-id }
      {
        patient-id: patient-id,
        worker-id: worker-id,
        visit-date: burn-block-height,
        visit-type: visit-type,
        services-provided: services-provided,
        health-assessment: health-assessment,
        follow-up-needed: follow-up-needed,
        follow-up-date: follow-up-date,
        outcome-status: outcome-status,
        notes: none
      }
    )
    
    ;; Update worker visit count
    (map-set health-workers
      { worker-id: worker-id }
      (merge worker { total-visits-completed: (+ (get total-visits-completed worker) u1) })
    )
    
    (var-set next-visit-id (+ visit-id u1))
    (ok visit-id)
  )
)

;; Create health education program (administrators only)
(define-public (create-education-program
    (title (string-ascii 100))
    (description (string-ascii 400))
    (category (string-ascii 50))
    (target-audience (string-ascii 100))
    (delivery-method (string-ascii 50))
    (materials-needed (string-ascii 200))
    (duration-hours uint))
  (let
    (
      (program-id (var-get next-program-id))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    
    (map-set education-programs
      { program-id: program-id }
      {
        title: title,
        description: description,
        category: category,
        target-audience: target-audience,
        delivery-method: delivery-method,
        materials-needed: materials-needed,
        duration-hours: duration-hours,
        created-by: tx-sender,
        active: true
      }
    )
    
    (var-set next-program-id (+ program-id u1))
    (ok program-id)
  )
)

;; Enroll in education program (administrators only - simplified)
(define-public (enroll-in-program (program-id uint) (participant-id uint) (participant-type (string-ascii 20)))
  (let
    (
      (program (unwrap! (map-get? education-programs { program-id: program-id }) ERR-NOT-FOUND))
      (admin-data (map-get? program-administrators { admin: tx-sender }))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    (asserts! (get active program) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? program-participation { program-id: program-id, participant-id: participant-id })) ERR-ALREADY-EXISTS)
    
    (map-set program-participation
      { program-id: program-id, participant-id: participant-id }
      {
        participant-type: participant-type,
        enrollment-date: burn-block-height,
        completion-status: "enrolled",
        completion-date: none,
        feedback-score: none,
        certificate-issued: false
      }
    )
    (ok true)
  )
)

;; Record health outcome (administrators only - simplified)
(define-public (record-health-outcome
    (patient-id uint)
    (measured-by-worker-id uint)
    (outcome-type (string-ascii 50))
    (baseline-value (string-ascii 50))
    (current-value (string-ascii 50))
    (improvement-percent uint))
  (let
    (
      (admin-data (map-get? program-administrators { admin: tx-sender }))
      (patient (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
      (worker (unwrap! (map-get? health-workers { worker-id: measured-by-worker-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-some admin-data) ERR-NOT-AUTHORIZED)
    (asserts! (get authorized (unwrap! admin-data ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
    
    (map-set health-outcomes
      { patient-id: patient-id, outcome-date: burn-block-height }
      {
        measured-by: measured-by-worker-id,
        outcome-type: outcome-type,
        baseline-value: baseline-value,
        current-value: current-value,
        improvement-percent: improvement-percent,
        notes: none,
        verified: true
      }
    )
    (ok true)
  )
)


;; Read-only functions

;; Get health worker details
(define-read-only (get-health-worker (worker-id uint))
  (map-get? health-workers { worker-id: worker-id })
)

;; Get patient profile
(define-read-only (get-patient (patient-id uint))
  (map-get? patient-profiles { patient-id: patient-id })
)

;; Get health visit
(define-read-only (get-visit (visit-id uint))
  (map-get? health-visits { visit-id: visit-id })
)

;; Get education program
(define-read-only (get-program (program-id uint))
  (map-get? education-programs { program-id: program-id })
)

;; Get health outcome
(define-read-only (get-outcome (patient-id uint) (outcome-date uint))
  (map-get? health-outcomes { patient-id: patient-id, outcome-date: outcome-date })
)

;; Get worker metrics
(define-read-only (get-worker-metrics (worker-id uint) (period uint))
  (map-get? worker-metrics { worker-id: worker-id, period: period })
)

;; Get next IDs
(define-read-only (get-next-worker-id)
  (var-get next-worker-id)
)

(define-read-only (get-next-patient-id)
  (var-get next-patient-id)
)

(define-read-only (get-next-visit-id)
  (var-get next-visit-id)
)

(define-read-only (get-next-program-id)
  (var-get next-program-id)
)


;; title: health-worker
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

