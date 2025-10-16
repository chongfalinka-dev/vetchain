;; VetChain Livestock Registry Contract
;; Manages livestock health records, treatments, vaccinations, and ownership

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_PARAMS (err u400))
(define-constant ERR_QUARANTINED (err u403))
(define-constant ERR_EXPIRED_TREATMENT (err u410))
(define-constant ERR_INVALID_VETERINARIAN (err u411))

;; Health status constants
(define-constant HEALTH_HEALTHY u0)
(define-constant HEALTH_ILL u1)
(define-constant HEALTH_QUARANTINED u2)
(define-constant HEALTH_RECOVERING u3)
(define-constant HEALTH_DECEASED u4)

;; Animal type constants
(define-constant TYPE_CATTLE u0)
(define-constant TYPE_SHEEP u1)
(define-constant TYPE_PIG u2)
(define-constant TYPE_GOAT u3)
(define-constant TYPE_HORSE u4)
(define-constant TYPE_POULTRY u5)

;; Treatment type constants
(define-constant TREATMENT_VACCINATION u0)
(define-constant TREATMENT_MEDICATION u1)
(define-constant TREATMENT_SURGERY u2)
(define-constant TREATMENT_PREVENTIVE u3)
(define-constant TREATMENT_EMERGENCY u4)

;; Data Variables
(define-data-var animal-counter uint u0)
(define-data-var treatment-counter uint u0)
(define-data-var total-animals uint u0)
(define-data-var quarantine-period uint u2016) ;; blocks (~2 weeks)
(define-data-var contract-paused bool false)

;; Data Maps

;; Core livestock registry
(define-map livestock-registry
  { animal-id: uint }
  {
    owner: principal,
    species: (string-ascii 32),
    breed: (string-ascii 64),
    gender: (string-ascii 16),
    birth-date: uint,
    registration-date: uint,
    microchip-id: (string-ascii 32),
    health-status: uint,
    location: (string-ascii 128),
    quarantine-until: (optional uint),
    is-active: bool
  }
)

;; Treatment records
(define-map treatment-records
  { treatment-id: uint }
  {
    animal-id: uint,
    veterinarian: principal,
    treatment-type: uint,
    treatment-name: (string-ascii 128),
    medication: (string-ascii 128),
    dosage: (string-ascii 64),
    diagnosis: (string-ascii 256),
    treatment-date: uint,
    follow-up-date: (optional uint),
    notes: (string-ascii 512),
    cost: uint,
    is-completed: bool
  }
)

;; Vaccination records
(define-map vaccination-records
  { animal-id: uint, vaccine-name: (string-ascii 64) }
  {
    vaccination-date: uint,
    veterinarian: principal,
    batch-number: (string-ascii 32),
    expiry-date: uint,
    next-due-date: (optional uint),
    adverse-reactions: (string-ascii 256)
  }
)

;; Health monitoring data
(define-map health-monitoring
  { animal-id: uint, check-date: uint }
  {
    weight: uint, ;; in kg
    temperature: uint, ;; in celsius * 10 (380 = 38.0C)
    heart-rate: uint,
    symptoms: (string-ascii 256),
    veterinarian: (optional principal),
    alert-level: uint, ;; 0=normal, 1=watch, 2=urgent
    notes: (string-ascii 256)
  }
)

;; Breeding records
(define-map breeding-records
  { animal-id: uint }
  {
    sire-id: (optional uint),
    dam-id: (optional uint),
    breeding-date: (optional uint),
    expected-birth: (optional uint),
    actual-birth: (optional uint),
    offspring-count: uint,
    breeding-notes: (string-ascii 256)
  }
)

;; Ownership history
(define-map ownership-history
  { animal-id: uint, transfer-date: uint }
  {
    previous-owner: principal,
    new-owner: principal,
    transfer-reason: (string-ascii 128),
    transfer-price: (optional uint),
    health-certificate: (string-ascii 128)
  }
)

;; Veterinarian profiles
(define-map veterinarian-profiles
  { vet-address: principal }
  {
    license-number: (string-ascii 64),
    name: (string-ascii 128),
    specialization: (string-ascii 128),
    clinic-address: (string-ascii 256),
    is-verified: bool,
    reputation-score: uint,
    treatments-performed: uint,
    joined-date: uint
  }
)

;; Animal health alerts
(define-map health-alerts
  { alert-id: uint }
  {
    animal-id: uint,
    alert-type: (string-ascii 64),
    severity: uint, ;; 1=low, 2=medium, 3=high, 4=critical
    description: (string-ascii 256),
    created-date: uint,
    resolved-date: (optional uint),
    resolved-by: (optional principal),
    is-resolved: bool
  }
)

;; Disease outbreak tracking
(define-map outbreak-tracking
  { outbreak-id: uint }
  {
    disease-name: (string-ascii 128),
    affected-animals: (list 50 uint),
    location: (string-ascii 128),
    start-date: uint,
    end-date: (optional uint),
    containment-measures: (string-ascii 512),
    veterinarian-in-charge: principal,
    is-contained: bool
  }
)

;; Helper Functions

;; Check if contract is paused
(define-private (is-contract-paused)
  (var-get contract-paused)
)

;; Check if animal exists
(define-private (animal-exists (animal-id uint))
  (is-some (map-get? livestock-registry { animal-id: animal-id }))
)

;; Check if user is animal owner
(define-private (is-animal-owner (animal-id uint) (user principal))
  (match (map-get? livestock-registry { animal-id: animal-id })
    animal-data (is-eq (get owner animal-data) user)
    false
  )
)

;; Check if user is verified veterinarian
(define-private (is-verified-veterinarian (vet principal))
  (match (map-get? veterinarian-profiles { vet-address: vet })
    vet-data (get is-verified vet-data)
    false
  )
)

;; Check if animal is quarantined
(define-private (is-animal-quarantined (animal-id uint))
  (match (map-get? livestock-registry { animal-id: animal-id })
    animal-data (match (get quarantine-until animal-data)
      quarantine-end (> quarantine-end stacks-block-height)
      false
    )
    false
  )
)

;; Generate unique microchip ID
(define-private (generate-microchip-id (animal-id uint))
  "VTC-MICROCHIP-ID"
)

;; Update veterinarian stats
(define-private (update-vet-stats (vet principal))
  (match (map-get? veterinarian-profiles { vet-address: vet })
    vet-data (map-set veterinarian-profiles { vet-address: vet }
      (merge vet-data {
        treatments-performed: (+ (get treatments-performed vet-data) u1),
        reputation-score: (+ (get reputation-score vet-data) u10)
      })
    )
    false
  )
)

;; Public Functions

;; Register new livestock
(define-public (register-livestock
  (species (string-ascii 32))
  (breed (string-ascii 64))
  (gender (string-ascii 16))
  (birth-date uint)
  (location (string-ascii 128))
)
  (let (
    (animal-id (+ (var-get animal-counter) u1))
    (microchip-id (generate-microchip-id animal-id))
  )
    (asserts! (not (is-contract-paused)) (err u500))
    (asserts! (> birth-date u0) ERR_INVALID_PARAMS)
    
    ;; Register the animal
    (map-set livestock-registry { animal-id: animal-id }
      {
        owner: tx-sender,
        species: species,
        breed: breed,
        gender: gender,
        birth-date: birth-date,
        registration-date: stacks-block-height,
        microchip-id: microchip-id,
        health-status: HEALTH_HEALTHY,
        location: location,
        quarantine-until: none,
        is-active: true
      }
    )
    
    ;; Initialize breeding record
    (map-set breeding-records { animal-id: animal-id }
      {
        sire-id: none,
        dam-id: none,
        breeding-date: none,
        expected-birth: none,
        actual-birth: (some birth-date),
        offspring-count: u0,
        breeding-notes: ""
      }
    )
    
    ;; Update counters
    (var-set animal-counter animal-id)
    (var-set total-animals (+ (var-get total-animals) u1))
    
    (ok animal-id)
  )
)

;; Add treatment record
(define-public (add-treatment-record
  (animal-id uint)
  (treatment-type uint)
  (treatment-name (string-ascii 128))
  (medication (string-ascii 128))
  (dosage (string-ascii 64))
  (diagnosis (string-ascii 256))
  (follow-up-days (optional uint))
  (cost uint)
)
  (let (
    (treatment-id (+ (var-get treatment-counter) u1))
    (follow-up-date (match follow-up-days
      days (some (+ stacks-block-height (* days u144))) ;; blocks per day
      none
    ))
  )
    (asserts! (animal-exists animal-id) ERR_NOT_FOUND)
    (asserts! (is-verified-veterinarian tx-sender) ERR_INVALID_VETERINARIAN)
    (asserts! (not (is-animal-quarantined animal-id)) ERR_QUARANTINED)
    (asserts! (<= treatment-type TREATMENT_EMERGENCY) ERR_INVALID_PARAMS)
    
    ;; Record the treatment
    (map-set treatment-records { treatment-id: treatment-id }
      {
        animal-id: animal-id,
        veterinarian: tx-sender,
        treatment-type: treatment-type,
        treatment-name: treatment-name,
        medication: medication,
        dosage: dosage,
        diagnosis: diagnosis,
        treatment-date: stacks-block-height,
        follow-up-date: follow-up-date,
        notes: "",
        cost: cost,
        is-completed: (if (is-none follow-up-date) true false)
      }
    )
    
    ;; Update veterinarian stats
    (update-vet-stats tx-sender)
    (var-set treatment-counter treatment-id)
    
    (ok treatment-id)
  )
)

;; Record vaccination
(define-public (record-vaccination
  (animal-id uint)
  (vaccine-name (string-ascii 64))
  (batch-number (string-ascii 32))
  (expiry-date uint)
  (next-due-months (optional uint))
)
  (let (
    (next-due-date (match next-due-months
      months (some (+ stacks-block-height (* months u4320))) ;; ~1 month in blocks
      none
    ))
  )
    (asserts! (animal-exists animal-id) ERR_NOT_FOUND)
    (asserts! (is-verified-veterinarian tx-sender) ERR_INVALID_VETERINARIAN)
    (asserts! (> expiry-date stacks-block-height) ERR_INVALID_PARAMS)
    
    ;; Record the vaccination
    (map-set vaccination-records { animal-id: animal-id, vaccine-name: vaccine-name }
      {
        vaccination-date: stacks-block-height,
        veterinarian: tx-sender,
        batch-number: batch-number,
        expiry-date: expiry-date,
        next-due-date: next-due-date,
        adverse-reactions: ""
      }
    )
    
    ;; Update veterinarian stats
    (update-vet-stats tx-sender)
    
    (ok true)
  )
)

;; Update health status
(define-public (update-health-status
  (animal-id uint)
  (new-status uint)
  (weight uint)
  (temperature uint)
  (symptoms (string-ascii 256))
)
  (let (
    (animal-data (unwrap! (map-get? livestock-registry { animal-id: animal-id }) ERR_NOT_FOUND))
  )
    (asserts! (or
      (is-animal-owner animal-id tx-sender)
      (is-verified-veterinarian tx-sender)
    ) ERR_UNAUTHORIZED)
    (asserts! (<= new-status HEALTH_DECEASED) ERR_INVALID_PARAMS)
    
    ;; Update animal health status
    (map-set livestock-registry { animal-id: animal-id }
      (merge animal-data { health-status: new-status })
    )
    
    ;; Record health monitoring data
    (map-set health-monitoring { animal-id: animal-id, check-date: stacks-block-height }
      {
        weight: weight,
        temperature: temperature,
        heart-rate: u0, ;; placeholder
        symptoms: symptoms,
        veterinarian: (if (is-verified-veterinarian tx-sender) (some tx-sender) none),
        alert-level: (if (is-eq new-status HEALTH_ILL) u2 u0),
        notes: ""
      }
    )
    
    (ok true)
  )
)

;; Quarantine animal
(define-public (quarantine-animal
  (animal-id uint)
  (quarantine-days uint)
  (reason (string-ascii 256))
)
  (let (
    (animal-data (unwrap! (map-get? livestock-registry { animal-id: animal-id }) ERR_NOT_FOUND))
    (quarantine-end (+ stacks-block-height (* quarantine-days u144)))
  )
    (asserts! (is-verified-veterinarian tx-sender) ERR_INVALID_VETERINARIAN)
    (asserts! (> quarantine-days u0) ERR_INVALID_PARAMS)
    
    ;; Set quarantine status
    (map-set livestock-registry { animal-id: animal-id }
      (merge animal-data {
        health-status: HEALTH_QUARANTINED,
        quarantine-until: (some quarantine-end)
      })
    )
    
    (ok true)
  )
)

;; Transfer ownership
(define-public (transfer-ownership
  (animal-id uint)
  (new-owner principal)
  (transfer-reason (string-ascii 128))
  (transfer-price (optional uint))
)
  (let (
    (animal-data (unwrap! (map-get? livestock-registry { animal-id: animal-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-animal-owner animal-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (not (is-animal-quarantined animal-id)) ERR_QUARANTINED)
    (asserts! (is-eq (get health-status animal-data) HEALTH_HEALTHY) (err u412))
    
    ;; Record ownership transfer
    (map-set ownership-history { animal-id: animal-id, transfer-date: stacks-block-height }
      {
        previous-owner: tx-sender,
        new-owner: new-owner,
        transfer-reason: transfer-reason,
        transfer-price: transfer-price,
        health-certificate: "Health verified for transfer"
      }
    )
    
    ;; Update animal ownership
    (map-set livestock-registry { animal-id: animal-id }
      (merge animal-data { owner: new-owner })
    )
    
    (ok true)
  )
)

;; Register veterinarian
(define-public (register-veterinarian
  (license-number (string-ascii 64))
  (name (string-ascii 128))
  (specialization (string-ascii 128))
  (clinic-address (string-ascii 256))
)
  (begin
    (asserts! (is-none (map-get? veterinarian-profiles { vet-address: tx-sender })) ERR_ALREADY_EXISTS)
    
    (map-set veterinarian-profiles { vet-address: tx-sender }
      {
        license-number: license-number,
        name: name,
        specialization: specialization,
        clinic-address: clinic-address,
        is-verified: false, ;; Requires DAO verification
        reputation-score: u0,
        treatments-performed: u0,
        joined-date: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Complete treatment follow-up
(define-public (complete-treatment-followup
  (treatment-id uint)
  (notes (string-ascii 512))
  (successful bool)
)
  (let (
    (treatment-data (unwrap! (map-get? treatment-records { treatment-id: treatment-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get veterinarian treatment-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-completed treatment-data)) (err u413))
    
    ;; Update treatment record
    (map-set treatment-records { treatment-id: treatment-id }
      (merge treatment-data {
        notes: notes,
        is-completed: true
      })
    )
    
    ;; Update animal health status if treatment successful
    (if successful
      (match (map-get? livestock-registry { animal-id: (get animal-id treatment-data) })
        animal-data (map-set livestock-registry { animal-id: (get animal-id treatment-data) }
          (merge animal-data { health-status: HEALTH_HEALTHY })
        )
        false
      )
      true
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get animal details
(define-read-only (get-animal (animal-id uint))
  (map-get? livestock-registry { animal-id: animal-id })
)

;; Get treatment record
(define-read-only (get-treatment (treatment-id uint))
  (map-get? treatment-records { treatment-id: treatment-id })
)

;; Get vaccination record
(define-read-only (get-vaccination (animal-id uint) (vaccine-name (string-ascii 64)))
  (map-get? vaccination-records { animal-id: animal-id, vaccine-name: vaccine-name })
)

;; Get health monitoring data
(define-read-only (get-health-data (animal-id uint) (check-date uint))
  (map-get? health-monitoring { animal-id: animal-id, check-date: check-date })
)

;; Get veterinarian profile
(define-read-only (get-veterinarian (vet-address principal))
  (map-get? veterinarian-profiles { vet-address: vet-address })
)

;; Get breeding record
(define-read-only (get-breeding-record (animal-id uint))
  (map-get? breeding-records { animal-id: animal-id })
)

;; Check if animal is healthy for transfer
(define-read-only (is-transfer-eligible (animal-id uint))
  (match (map-get? livestock-registry { animal-id: animal-id })
    animal-data (and
      (is-eq (get health-status animal-data) HEALTH_HEALTHY)
      (not (is-animal-quarantined animal-id))
      (get is-active animal-data)
    )
    false
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-animals: (var-get total-animals),
    animal-counter: (var-get animal-counter),
    treatment-counter: (var-get treatment-counter),
    is-paused: (var-get contract-paused)
  }
)

;; Admin functions

;; Verify veterinarian (DAO governance will call this)
(define-public (verify-veterinarian (vet-address principal))
  (let (
    (vet-data (unwrap! (map-get? veterinarian-profiles { vet-address: vet-address }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED) ;; In real implementation, this would be DAO
    
    (map-set veterinarian-profiles { vet-address: vet-address }
      (merge vet-data { is-verified: true })
    )
    
    (ok true)
  )
)

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused paused)
    (ok true)
  )
)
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

