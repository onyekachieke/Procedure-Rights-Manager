# Medical Consent Management System Contract

A blockchain-based platform for managing patient consent authorizations for medical procedures. This smart contract enables patients to grant, revoke, and manage consent for healthcare providers to perform specific medical procedures, with built-in expiration handling, audit trails, and cryptographic verification.

## Overview

The Medical Consent Management System provides a transparent, immutable, and auditable framework for managing medical consent. All consent records are permanently recorded on-chain, ensuring compliance, accountability, and patient autonomy over their medical decisions.

## Key Features

- **Patient Self-Registration**: Patients can register themselves in the system
- **Provider Management**: Contract owner can register and manage healthcare providers
- **Procedure Definitions**: Authorized providers can define medical procedures requiring consent
- **Consent Granting**: Patients can grant time-bound consent for specific procedures
- **Consent Revocation**: Patients can revoke consent at any time
- **Expiration Management**: Automatic consent expiration based on block height
- **Audit Trail**: Immutable record of all consent-related actions
- **Access Control**: Role-based permissions for patients, providers, and administrators
- **Batch Verification**: Check consent status for multiple procedures simultaneously
- **Emergency Controls**: Administrative override capabilities for exceptional circumstances

## Architecture

### Data Structures

**Registered Patients**
- Unique patient ID
- Registration block height
- Account active status

**Authorized Providers**
- Unique provider ID
- Full name (max 50 characters)
- Medical license number (max 30 characters)
- Registration block height
- Authorization active status

**Medical Procedures**
- Procedure name (max 100 characters)
- Procedure description (max 500 characters)
- Risk level (1-5 scale)
- Created by provider
- Creation block height
- Procedure active status

**Consent Records**
- Unique consent ID
- Current status (active/revoked/expired)
- Consent granted block
- Consent expiration block
- Consent revoked block (optional)
- Additional notes (optional, max 200 characters)
- Witness principal (optional)

**Consent Audit Trail**
- Patient address
- Medical procedure ID
- Healthcare provider
- Action performed
- Action block height
- Status before action

### Constants

**Error Codes**
- ERR-UNAUTHORIZED-ACCESS (u100)
- ERR-PATIENT-NOT-FOUND (u101)
- ERR-CONSENT-NOT-FOUND (u102)
- ERR-INVALID-PROCEDURE-ID (u103)
- ERR-CONSENT-ALREADY-EXISTS (u104)
- ERR-CONSENT-EXPIRED (u105)
- ERR-INVALID-EXPIRY-TIME (u106)
- ERR-PROVIDER-NOT-AUTHORIZED (u107)
- ERR-INVALID-CONSENT-STATUS (u108)
- ERR-PATIENT-ALREADY-REGISTERED (u109)
- ERR-PROVIDER-NOT-REGISTERED (u110)
- ERR-INVALID-INPUT (u111)
- ERR-INVALID-STRING-LENGTH (u112)

**Status Codes**
- consent-status-active (u1)
- consent-status-revoked (u2)
- consent-status-expired (u3)

**Business Rules**
- Minimum consent duration: 86,400 blocks
- Maximum procedure name length: 100 characters
- Maximum provider name length: 50 characters
- Maximum license number length: 30 characters
- Maximum description length: 500 characters
- Maximum notes length: 200 characters
- Maximum reason length: 100 characters

## Public Functions

### Patient Functions

**enroll-as-patient**
```clarity
(enroll-as-patient)
```
Allows a patient to self-register in the consent management system. Returns the newly assigned patient ID upon successful registration.

**authorize-medical-procedure**
```clarity
(authorize-medical-procedure 
  (target-procedure-id uint)
  (target-provider principal)
  (consent-duration-blocks uint)
  (patient-notes (optional (string-ascii 200)))
  (witness-address (optional principal)))
```
Allows patients to grant consent for a specific procedure to a healthcare provider. Duration is specified in blocks and must meet minimum requirements (86,400 blocks). Optional witness can be provided for additional verification. Returns the newly assigned consent ID.

**revoke-medical-consent**
```clarity
(revoke-medical-consent 
  (target-procedure-id uint)
  (target-provider principal))
```
Allows patients to revoke previously granted consent for a medical procedure. Only active consents can be revoked. Returns true upon successful revocation.

### Provider Functions

**define-medical-procedure**
```clarity
(define-medical-procedure 
  (procedure-name (string-ascii 100))
  (procedure-description (string-ascii 500))
  (risk-level uint))
```
Allows authorized providers to define new medical procedures requiring consent. Risk level must be between 1 (lowest) and 5 (highest). Returns the newly assigned procedure ID.

### Administrative Functions

**enroll-healthcare-provider**
```clarity
(enroll-healthcare-provider 
  (provider-principal principal)
  (full-name (string-ascii 50))
  (license-number (string-ascii 30)))
```
Contract owner only. Registers a new healthcare provider with credentials. Returns the newly assigned provider ID.

**perform-emergency-revocation**
```clarity
(perform-emergency-revocation 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
  (revocation-reason (string-ascii 100)))
```
Contract owner only. Performs emergency revocation of consent in exceptional circumstances requiring administrative intervention. Requires a reason to be provided for audit purposes.

**revoke-provider-authorization**
```clarity
(revoke-provider-authorization (target-provider principal))
```
Contract owner only. Revokes authorization for a healthcare provider, preventing them from creating new procedures or receiving new consents. Existing consents remain valid.

## Read-Only Functions

**check-consent-validity**
```clarity
(check-consent-validity 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal))
```
Verifies whether active consent exists between a patient and provider for a procedure. Checks both consent status and expiration time. Returns true if consent is valid and active.

**lookup-patient-record**
```clarity
(lookup-patient-record (target-patient principal))
```
Retrieves patient enrollment information by principal address.

**lookup-provider-record**
```clarity
(lookup-provider-record (target-provider principal))
```
Retrieves healthcare provider credentials and authorization status.

**lookup-procedure-details**
```clarity
(lookup-procedure-details (target-procedure-id uint))
```
Retrieves medical procedure details by procedure ID.

**lookup-consent-record**
```clarity
(lookup-consent-record 
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal))
```
Retrieves consent record with built-in access control. Only the patient, provider, or contract owner can access consent details.

**lookup-audit-entry**
```clarity
(lookup-audit-entry (target-consent-id uint))
```
Retrieves audit trail entry for a specific consent action.

**check-expiration-warning**
```clarity
(check-expiration-warning
  (target-patient principal)
  (target-procedure-id uint)
  (target-provider principal)
  (warning-threshold-blocks uint))
```
Checks whether a consent is approaching its expiration date. Warning threshold is specified in blocks before expiration. Returns true if consent is active and within the warning window.

**verify-multiple-consents**
```clarity
(verify-multiple-consents
  (target-patient principal)
  (procedure-id-list (list 10 uint))
  (target-provider principal))
```
Verifies consent status for multiple procedures in a single call. Accepts a list of up to 10 procedure IDs. Returns a list of boolean values indicating consent status for each procedure.

## Usage Examples

### Patient Registration and Consent Granting

```clarity
;; Patient registers themselves
(contract-call? .medical-consent enroll-as-patient)

;; Patient grants consent for procedure 1 to provider
;; Duration: 86,400 blocks (minimum)
;; With optional notes and witness
(contract-call? .medical-consent authorize-medical-procedure 
  u1 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u86400
  (some "Patient agrees to procedure")
  (some 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE))
```

### Provider Operations

```clarity
;; Provider defines a new medical procedure
(contract-call? .medical-consent define-medical-procedure
  "Cardiac Catheterization"
  "Minimally invasive procedure to diagnose and treat cardiovascular conditions"
  u3)
```

### Consent Verification

```clarity
;; Check if consent is valid
(contract-call? .medical-consent check-consent-validity
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  u1
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)

;; Check multiple consents at once
(contract-call? .medical-consent verify-multiple-consents
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  (list u1 u2 u3)
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

### Consent Revocation

```clarity
;; Patient revokes consent
(contract-call? .medical-consent revoke-medical-consent
  u1
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

## Security Considerations

- All consent records are immutable and permanently stored on-chain
- Access control is enforced at multiple levels (patient, provider, administrator)
- Principal address validation prevents zero address usage
- String length validation prevents overflow attacks
- Consent expiration is enforced automatically based on block height
- Audit trail provides complete transparency of all actions
- Emergency revocation requires administrative privileges and documented reasoning

## Compliance and Privacy

- All consent actions are recorded with timestamps and actor information
- Consent records can only be accessed by authorized parties
- Patients maintain full control over their consent status
- Audit trail ensures accountability and traceability
- System supports witness verification for additional legal protection

## Limitations

- Consent duration is measured in blocks, not calendar time
- Maximum of 10 procedures can be verified in batch operations
- String length limits apply to all text fields
- Once granted, consent cannot be modified, only revoked
- Expired consents cannot be reactivated, new consent must be granted