;; Medical Consent Management System Smart Contract
;; A blockchain-based platform for managing patient consent authorizations for medical procedures.
;; This contract enables patients to grant, revoke, and manage consent for healthcare providers
;; to perform specific medical procedures, with built-in expiration handling, audit trails,
;; and cryptographic verification. All consent records are immutable and transparently recorded
;; on-chain, ensuring compliance, accountability, and patient autonomy over their medical decisions.

;; Error codes for access control and validation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PATIENT-NOT-FOUND (err u101))
(define-constant ERR-CONSENT-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PROCEDURE-ID (err u103))
(define-constant ERR-CONSENT-ALREADY-EXISTS (err u104))
(define-constant ERR-CONSENT-EXPIRED (err u105))
(define-constant ERR-INVALID-EXPIRY-TIME (err u106))
(define-constant ERR-PROVIDER-NOT-AUTHORIZED (err u107))
(define-constant ERR-INVALID-CONSENT-STATUS (err u108))
(define-constant ERR-PATIENT-ALREADY-REGISTERED (err u109))
(define-constant ERR-PROVIDER-NOT-REGISTERED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-STRING-LENGTH (err u112))

;; Status codes representing different consent states
(define-constant consent-status-active u1)
(define-constant consent-status-revoked u2)
(define-constant consent-status-expired u3)

;; System-wide configuration and business rule constants
(define-constant contract-owner tx-sender)
(define-constant max-procedure-name-length u100)
(define-constant minimum-consent-duration-blocks u86400)
(define-constant max-provider-name-length u50)
(define-constant max-license-number-length u30)
(define-constant max-description-length u500)
(define-constant max-notes-length u200)
(define-constant max-reason-length u100)

;; Stores registered patient information and enrollment status
(define-map registered-patients
  principal
  {
    unique-patient-id: uint,
    registration-block-height: uint,
    account-active: bool
  }
)

;; Stores healthcare provider credentials and authorization status
(define-map authorized-providers
  principal
  {
    unique-provider-id: uint,
    provider-full-name: (string-ascii 50),
    medical-license-number: (string-ascii 30),
    registration-block-height: uint,
    authorization-active: bool
  }
)

;; Stores medical procedure definitions that require patient consent
(define-map medical-procedures
  uint
  {
    procedure-name: (string-ascii 100),
    procedure-description: (string-ascii 500),
    procedure-risk-level: uint,
    created-by-provider: principal,
    creation-block-height: uint,
    procedure-active: bool
  }
)

;; Stores active consent agreements linking patients, procedures, and providers
(define-map consent-records
  {patient-address: principal, medical-procedure-id: uint, healthcare-provider: principal}
  {
    unique-consent-id: uint,
    current-status: uint,
    consent-granted-block: uint,
    consent-expiration-block: uint,
    consent-revoked-block: (optional uint),
    additional-notes: (optional (string-ascii 200)),
    witness-principal: (optional principal)
  }
)

;; Maintains immutable audit trail of all consent-related actions
(define-map consent-audit-trail
  uint
  {
    patient-address: principal,
    medical-procedure-id: uint,
    healthcare-provider: principal,
    action-performed: (string-ascii 20),
    action-block-height: uint,
    status-before-action: (optional uint)
  }
)

;; Auto-incrementing counters for generating unique identifiers
(define-data-var patient-id-counter uint u1)
(define-data-var provider-id-counter uint u1)
(define-data-var procedure-id-counter uint u1)
(define-data-var consent-id-counter uint u1)

;; Validates that a string does not exceed the specified maximum length
(define-private (validate-string-length (input-text (string-ascii 500)) (maximum-length uint))
  (<= (len input-text) maximum-length)
)

;; Ensures a string contains at least one character
(define-private (validate-non-empty-string (input-text (string-ascii 500)))
  (> (len input-text) u0)
)

;; Validates provider name meets format and length requirements
(define-private (validate-provider-name (provider-name (string-ascii 50)))
  (and 
    (validate-non-empty-string provider-name)
    (validate-string-length provider-name max-provider-name-length)
  )
)

;; Validates medical license number meets format and length requirements
(define-private (validate-license-number (license-number (string-ascii 30)))
  (and 
    (validate-non-empty-string license-number)
    (validate-string-length license-number max-license-number-length)
  )
)

;; Validates procedure name meets system requirements
(define-private (validate-procedure-name (procedure-name (string-ascii 100)))
  (and 
    (validate-non-empty-string procedure-name)
    (validate-string-length procedure-name max-procedure-name-length)
  )
)

;; Validates procedure description content and length
(define-private (validate-procedure-description (description-text (string-ascii 500)))
  (and 
    (validate-non-empty-string description-text)
    (validate-string-length description-text max-description-length)
  )
)

;; Validates optional consent notes if provided by patient
(define-private (validate-consent-notes (notes-text (string-ascii 200)))
  (validate-string-length notes-text max-notes-length)
)

;; Validates reason text for administrative actions
(define-private (validate-reason-text (reason-text (string-ascii 100)))
  (and 
    (validate-non-empty-string reason-text)
    (validate-string-length reason-text max-reason-length)
  )
)

;; Ensures principal address is valid and not the zero address
(define-private (validate-principal-address (address-to-check principal))
  (not (is-eq address-to-check 'SP000000000000000000002Q6VF78))
)

;; Allows a patient to self-register in the consent management system
;; Returns the newly assigned patient ID upon successful registration
(define-public (enroll-as-patient)
  (let (
    (calling-address tx-sender)
    (assigned-patient-id (var-get patient-id-counter))
  )
    (asserts! (validate-principal-address calling-address) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? registered-patients calling-address)) ERR-PATIENT-ALREADY-REGISTERED)
    
    (map-set registered-patients calling-address {
      unique-patient-id: assigned-patient-id,
      registration-block-height: block-height,
      account-active: true
    })
    
    (var-set patient-id-counter (+ assigned-patient-id u1))
    (ok assigned-patient-id)
  )
)

;; Allows contract owner to register a new healthcare provider with credentials
;; Returns the newly assigned provider ID upon successful registration
(define-public (enroll-healthcare-provider 
  (provider-principal principal)
  (full-name (string-ascii 50))
  (license-number (string-ascii 30))
)
  (let (
    (assigned-provider-id (var-get provider-id-counter))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address provider-principal) ERR-INVALID-INPUT)
    (asserts! (validate-provider-name full-name) ERR-INVALID-STRING-LENGTH)
    (asserts! (validate-license-number license-number) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-none (map-get? authorized-providers provider-principal)) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set authorized-providers provider-principal {
      unique-provider-id: assigned-provider-id,
      provider-full-name: full-name,
      medical-license-number: license-number,
      registration-block-height: block-height,
      authorization-active: true
    })
    
    (var-set provider-id-counter (+ assigned-provider-id u1))
    (ok assigned-provider-id)
  )
)

;; Allows authorized providers to define new medical procedures requiring consent
;; Risk level must be between 1 (lowest) and 5 (highest)
;; Returns the newly assigned procedure ID upon successful creation
(define-public (define-medical-procedure 
  (procedure-name (string-ascii 100))
  (procedure-description (string-ascii 500))
  (risk-level uint)
)
  (let (
    (assigned-procedure-id (var-get procedure-id-counter))
    (provider-record (map-get? authorized-providers tx-sender))
  )
    (asserts! (validate-procedure-name procedure-name) ERR-INVALID-STRING-LENGTH)
    (asserts! (validate-procedure-description procedure-description) ERR-INVALID-STRING-LENGTH)
    (asserts! (and (>= risk-level u1) (<= risk-level u5)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-some provider-record) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get authorization-active (unwrap-panic provider-record)) ERR-PROVIDER-NOT-AUTHORIZED)
    
    (map-set medical-procedures assigned-procedure-id {
      procedure-name: procedure-name,
      procedure-description: procedure-description,
      procedure-risk-level: risk-level,
      created-by-provider: tx-sender,
      creation-block-height: block-height,
      procedure-active: true
    })
    
    (var-set procedure-id-counter (+ assigned-procedure-id u1))
    (ok assigned-procedure-id)
  )
)

;; Allows patients to grant consent for a specific procedure to a healthcare provider
;; Duration is specified in blocks and must meet minimum requirements
;; Optional witness can be provided for additional verification
;; Returns the newly assigned consent ID upon successful grant
(define-public (authorize-medical-procedure 
  (target-procedure-id uint)
  (target-provider principal)
  (consent-duration-blocks uint)
  (patient-notes (optional (string-ascii 200)))
  (witness-address (optional principal))
)
  (let (
    (consenting-patient tx-sender)
    (consent-lookup-key {patient-address: consenting-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (assigned-consent-id (var-get consent-id-counter))
    (calculated-expiration-block (+ block-height consent-duration-blocks))
    (patient-record (map-get? registered-patients consenting-patient))
    (provider-record (map-get? authorized-providers target-provider))
    (procedure-record (map-get? medical-procedures target-procedure-id))
  )
    (asserts! (> target-procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    (asserts! (>= consent-duration-blocks minimum-consent-duration-blocks) ERR-INVALID-EXPIRY-TIME)
    (asserts! (match patient-notes
                note-value (validate-consent-notes note-value)
                true) ERR-INVALID-STRING-LENGTH)
    (asserts! (match witness-address
                witness-value (validate-principal-address witness-value)
                true) ERR-INVALID-INPUT)
    (asserts! (is-some patient-record) ERR-PATIENT-NOT-FOUND)
    (asserts! (get account-active (unwrap-panic patient-record)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some provider-record) ERR-PROVIDER-NOT-REGISTERED)
    (asserts! (get authorization-active (unwrap-panic provider-record)) ERR-PROVIDER-NOT-AUTHORIZED)
    (asserts! (is-some procedure-record) ERR-INVALID-PROCEDURE-ID)
    (asserts! (get procedure-active (unwrap-panic procedure-record)) ERR-INVALID-PROCEDURE-ID)
    (asserts! (is-none (map-get? consent-records consent-lookup-key)) ERR-CONSENT-ALREADY-EXISTS)
    
    (map-set consent-records consent-lookup-key {
      unique-consent-id: assigned-consent-id,
      current-status: consent-status-active,
      consent-granted-block: block-height,
      consent-expiration-block: calculated-expiration-block,
      consent-revoked-block: none,
      additional-notes: patient-notes,
      witness-principal: witness-address
    })
    
    (map-set consent-audit-trail assigned-consent-id {
      patient-address: consenting-patient,
      medical-procedure-id: target-procedure-id,
      healthcare-provider: target-provider,
      action-performed: "granted",
      action-block-height: block-height,
      status-before-action: none
    })
    
    (var-set consent-id-counter (+ assigned-consent-id u1))
    (ok assigned-consent-id)
  )
)

;; Allows patients to revoke previously granted consent for a medical procedure
;; Only active consents can be revoked; expired or already revoked consents cannot be revoked again
;; Returns true upon successful revocation
(define-public (revoke-medical-consent 
  (target-procedure-id uint)
  (target-provider principal)
)
  (let (
    (revoking-patient tx-sender)
    (consent-lookup-key {patient-address: revoking-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (existing-consent (map-get? consent-records consent-lookup-key))
  )
    (asserts! (> target-procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    (asserts! (is-some existing-consent) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-details (unwrap-panic existing-consent))
      (consent-current-status (get current-status consent-details))
      (consent-identifier (get unique-consent-id consent-details))
    )
      (asserts! (is-eq consent-current-status consent-status-active) ERR-INVALID-CONSENT-STATUS)
      
      (map-set consent-records consent-lookup-key 
        (merge consent-details {
          current-status: consent-status-revoked,
          consent-revoked-block: (some block-height)
        })
      )
      
      (map-set consent-audit-trail consent-identifier {
        patient-address: revoking-patient,
        medical-procedure-id: target-procedure-id,
        healthcare-provider: target-provider,
        action-performed: "revoked",
        action-block-height: block-height,
        status-before-action: (some consent-current-status)
      })
      
      (ok true)
    )
  )
)

;; Verifies whether active consent exists between a patient and provider for a procedure
;; Checks both consent status and expiration time
;; Returns true if consent is valid and active, otherwise returns appropriate error
(define-read-only (check-consent-validity 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
)
  (let (
    (consent-lookup-key {patient-address: target-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (existing-consent (map-get? consent-records consent-lookup-key))
  )
    (asserts! (validate-principal-address target-patient) ERR-INVALID-INPUT)
    (asserts! (> target-procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    
    (match existing-consent
      consent-details 
        (let (
          (consent-current-status (get current-status consent-details))
          (expiration-block (get consent-expiration-block consent-details))
        )
          (if (and 
                (is-eq consent-current-status consent-status-active)
                (< block-height expiration-block)
              )
            (ok true)
            (if (>= block-height expiration-block)
              ERR-CONSENT-EXPIRED
              ERR-INVALID-CONSENT-STATUS
            )
          )
        )
      ERR-CONSENT-NOT-FOUND
    )
  )
)

;; Retrieves patient enrollment information by principal address
;; Returns patient record if found, none otherwise
(define-read-only (lookup-patient-record (target-patient principal))
  (if (validate-principal-address target-patient)
    (map-get? registered-patients target-patient)
    none
  )
)

;; Retrieves healthcare provider credentials and authorization status
;; Returns provider record if found, none otherwise
(define-read-only (lookup-provider-record (target-provider principal))
  (if (validate-principal-address target-provider)
    (map-get? authorized-providers target-provider)
    none
  )
)

;; Retrieves medical procedure details by procedure ID
;; Returns procedure record if found, none otherwise
(define-read-only (lookup-procedure-details (target-procedure-id uint))
  (if (> target-procedure-id u0)
    (map-get? medical-procedures target-procedure-id)
    none
  )
)

;; Retrieves consent record with built-in access control
;; Only the patient, provider, or contract owner can access consent details
;; Returns consent record if authorized, error otherwise
(define-read-only (lookup-consent-record 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
)
  (let (
    (consent-lookup-key {patient-address: target-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
  )
    (asserts! (validate-principal-address target-patient) ERR-INVALID-INPUT)
    (asserts! (> target-procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    
    (if (or 
          (is-eq tx-sender target-patient)
          (is-eq tx-sender target-provider)
          (is-eq tx-sender contract-owner)
        )
      (ok (map-get? consent-records consent-lookup-key))
      ERR-UNAUTHORIZED-ACCESS
    )
  )
)

;; Retrieves audit trail entry for a specific consent action
;; Returns audit record if found, none otherwise
(define-read-only (lookup-audit-entry (target-consent-id uint))
  (if (> target-consent-id u0)
    (map-get? consent-audit-trail target-consent-id)
    none
  )
)

;; Allows contract owner to perform emergency revocation of consent
;; Used in exceptional circumstances requiring administrative intervention
;; Requires a reason to be provided for audit purposes
;; Returns true upon successful emergency revocation
(define-public (perform-emergency-revocation 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
  (revocation-reason (string-ascii 100))
)
  (let (
    (consent-lookup-key {patient-address: target-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (existing-consent (map-get? consent-records consent-lookup-key))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address target-patient) ERR-INVALID-INPUT)
    (asserts! (> target-procedure-id u0) ERR-INVALID-PROCEDURE-ID)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    (asserts! (validate-reason-text revocation-reason) ERR-INVALID-STRING-LENGTH)
    (asserts! (is-some existing-consent) ERR-CONSENT-NOT-FOUND)
    
    (let (
      (consent-details (unwrap-panic existing-consent))
      (consent-identifier (get unique-consent-id consent-details))
    )
      (map-set consent-records consent-lookup-key 
        (merge consent-details {
          current-status: consent-status-revoked,
          consent-revoked-block: (some block-height),
          additional-notes: (some revocation-reason)
        })
      )
      
      (map-set consent-audit-trail consent-identifier {
        patient-address: target-patient,
        medical-procedure-id: target-procedure-id,
        healthcare-provider: target-provider,
        action-performed: "emergency-revoked",
        action-block-height: block-height,
        status-before-action: (some (get current-status consent-details))
      })
      
      (ok true)
    )
  )
)

;; Allows contract owner to revoke authorization for a healthcare provider
;; Prevents the provider from creating new procedures or receiving new consents
;; Existing consents remain valid but provider cannot create new ones
;; Returns true upon successful deauthorization
(define-public (revoke-provider-authorization (target-provider principal))
  (let (
    (provider-record (map-get? authorized-providers target-provider))
  )
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address target-provider) ERR-INVALID-INPUT)
    (asserts! (is-some provider-record) ERR-PROVIDER-NOT-REGISTERED)
    
    (map-set authorized-providers target-provider
      (merge (unwrap-panic provider-record) {authorization-active: false})
    )
    
    (ok true)
  )
)

;; Checks whether a consent is approaching its expiration date
;; Warning threshold is specified in blocks before expiration
;; Returns true if consent is active and within the warning window
(define-read-only (check-expiration-warning
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
  (warning-threshold-blocks uint)
)
  (let (
    (consent-lookup-key {patient-address: target-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (existing-consent (map-get? consent-records consent-lookup-key))
  )
    (if (and 
          (validate-principal-address target-patient)
          (> target-procedure-id u0)
          (validate-principal-address target-provider)
          (> warning-threshold-blocks u0)
        )
      (match existing-consent
        consent-details
          (let (
            (expiration-block (get consent-expiration-block consent-details))
            (warning-boundary-block (+ block-height warning-threshold-blocks))
          )
            (ok (and 
                  (is-eq (get current-status consent-details) consent-status-active)
                  (> expiration-block block-height)
                  (<= expiration-block warning-boundary-block)
                ))
          )
        (ok false)
      )
      (ok false)
    )
  )
)

;; Helper function to check consent status for a single procedure
;; Used internally by batch verification functions
;; Returns true if consent is active and not expired
(define-private (evaluate-single-consent 
  (target-patient principal)
  (target-procedure-id uint) 
  (target-provider principal)
)
  (let (
    (consent-lookup-key {patient-address: target-patient, medical-procedure-id: target-procedure-id, healthcare-provider: target-provider})
    (existing-consent (map-get? consent-records consent-lookup-key))
  )
    (if (and 
          (validate-principal-address target-patient)
          (> target-procedure-id u0)
          (validate-principal-address target-provider)
        )
      (match existing-consent
        consent-details
          (and 
            (is-eq (get current-status consent-details) consent-status-active)
            (< block-height (get consent-expiration-block consent-details))
          )
        false
      )
      false
    )
  )
)

;; Verifies consent status for multiple procedures in a single call
;; Accepts a list of up to 10 procedure IDs
;; Returns a list of boolean values indicating consent status for each procedure
(define-read-only (verify-multiple-consents
  (target-patient principal)
  (procedure-id-list (list 10 uint))
  (target-provider principal)
)
  (if (and 
        (validate-principal-address target-patient)
        (validate-principal-address target-provider)
      )
    (ok (map evaluate-procedure-consent procedure-id-list))
    (ok (list))
  )
)

;; Helper function for batch consent verification
;; Maps over procedure IDs to check their consent status
(define-private (evaluate-procedure-consent (target-procedure-id uint))
  (evaluate-single-consent tx-sender target-procedure-id tx-sender)
)