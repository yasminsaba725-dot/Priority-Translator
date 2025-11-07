;; capacity-check.clar
;; Validates scope against time/energy budget

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-insufficient-capacity (err u203))
(define-constant err-invalid-value (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-over-capacity (err u206))

(define-constant max-weekly-hours u40)
(define-constant max-energy-points u100)
(define-constant warning-threshold u80) ;; 80% capacity

;; Data Variables
(define-data-var capacity-profile-counter uint u0)
(define-data-var allocation-counter uint u0)

;; Data Maps

;; User capacity profiles: stores time and energy budgets
(define-map capacity-profiles
  { owner: principal }
  {
    weekly-hours-available: uint,
    weekly-hours-allocated: uint,
    energy-points-available: uint,
    energy-points-allocated: uint,
    last-updated: uint
  }
)

;; Task allocations: tracks resource allocation per task
(define-map task-allocations
  { allocation-id: uint }
  {
    owner: principal,
    task-id: uint,
    hours-allocated: uint,
    energy-points-allocated: uint,
    week-number: uint,
    created-at: uint,
    is-active: bool
  }
)

;; Weekly allocations: tracks total allocations per week
(define-map weekly-allocations
  { owner: principal, week-number: uint }
  {
    total-hours: uint,
    total-energy: uint,
    task-count: uint
  }
)

;; User allocation index: maps allocation IDs to users
(define-map user-allocation-index
  { owner: principal, index: uint }
  { allocation-id: uint }
)

(define-map user-allocation-count
  { owner: principal }
  { count: uint }
)

;; Read-only functions

(define-read-only (get-capacity-profile (owner principal))
  (map-get? capacity-profiles { owner: owner })
)

(define-read-only (get-task-allocation (allocation-id uint))
  (map-get? task-allocations { allocation-id: allocation-id })
)

(define-read-only (get-weekly-allocation (owner principal) (week-number uint))
  (default-to { total-hours: u0, total-energy: u0, task-count: u0 }
    (map-get? weekly-allocations { owner: owner, week-number: week-number }))
)

(define-read-only (get-available-capacity (owner principal))
  (match (get-capacity-profile owner)
    profile (ok {
      hours-remaining: (- (get weekly-hours-available profile) (get weekly-hours-allocated profile)),
      energy-remaining: (- (get energy-points-available profile) (get energy-points-allocated profile))
    })
    err-not-found
  )
)

(define-read-only (get-capacity-utilization (owner principal))
  (match (get-capacity-profile owner)
    profile 
      (let
        (
          (hours-util (/ (* (get weekly-hours-allocated profile) u100) (get weekly-hours-available profile)))
          (energy-util (/ (* (get energy-points-allocated profile) u100) (get energy-points-available profile)))
        )
        (ok {
          hours-utilization-percent: hours-util,
          energy-utilization-percent: energy-util,
          is-over-capacity: (or (> hours-util u100) (> energy-util u100)),
          is-near-capacity: (or (>= hours-util warning-threshold) (>= energy-util warning-threshold))
        })
      )
    err-not-found
  )
)

(define-read-only (check-task-feasibility (owner principal) (hours-required uint) (energy-required uint))
  (match (get-capacity-profile owner)
    profile
      (let
        (
          (hours-available (- (get weekly-hours-available profile) (get weekly-hours-allocated profile)))
          (energy-available (- (get energy-points-available profile) (get energy-points-allocated profile)))
        )
        (ok {
          is-feasible: (and (>= hours-available hours-required) (>= energy-available energy-required)),
          hours-deficit: (if (< hours-available hours-required) (- hours-required hours-available) u0),
          energy-deficit: (if (< energy-available energy-required) (- energy-required energy-available) u0)
        })
      )
    err-not-found
  )
)

(define-read-only (get-user-allocation-count (owner principal))
  (default-to { count: u0 }
    (map-get? user-allocation-count { owner: owner }))
)

;; Public functions

;; Initialize or update capacity profile
(define-public (set-capacity-profile (weekly-hours uint) (energy-points uint))
  (begin
    ;; Validate inputs
    (asserts! (and (> weekly-hours u0) (<= weekly-hours max-weekly-hours)) err-invalid-value)
    (asserts! (and (> energy-points u0) (<= energy-points max-energy-points)) err-invalid-value)
    
    ;; Get existing allocated values or default to 0
    (let
      (
        (existing-profile (default-to 
          { weekly-hours-available: u0, weekly-hours-allocated: u0, 
            energy-points-available: u0, energy-points-allocated: u0, 
            last-updated: u0 }
          (get-capacity-profile tx-sender)))
      )
      ;; Set or update profile
      (map-set capacity-profiles
        { owner: tx-sender }
        {
          weekly-hours-available: weekly-hours,
          weekly-hours-allocated: (get weekly-hours-allocated existing-profile),
          energy-points-available: energy-points,
          energy-points-allocated: (get energy-points-allocated existing-profile),
          last-updated: stacks-block-height
        }
      )
      
      (ok true)
    )
  )
)

;; Allocate capacity to a task
(define-public (allocate-capacity (task-id uint) 
                                 (hours uint) 
                                 (energy-points uint)
                                 (week-number uint))
  (let
    (
      (profile (unwrap! (get-capacity-profile tx-sender) err-not-found))
      (new-allocation-id (+ (var-get allocation-counter) u1))
      (weekly-alloc (get-weekly-allocation tx-sender week-number))
      (user-alloc-count (get count (get-user-allocation-count tx-sender)))
    )
    ;; Validate inputs
    (asserts! (> hours u0) err-invalid-value)
    (asserts! (> energy-points u0) err-invalid-value)
    (asserts! (and (>= week-number u1) (<= week-number u52)) err-invalid-value)
    
    ;; Check capacity
    (asserts! (<= (+ (get weekly-hours-allocated profile) hours) 
                 (get weekly-hours-available profile)) 
              err-insufficient-capacity)
    (asserts! (<= (+ (get energy-points-allocated profile) energy-points) 
                 (get energy-points-available profile)) 
              err-insufficient-capacity)
    
    ;; Create allocation
    (map-set task-allocations
      { allocation-id: new-allocation-id }
      {
        owner: tx-sender,
        task-id: task-id,
        hours-allocated: hours,
        energy-points-allocated: energy-points,
        week-number: week-number,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Update capacity profile
    (map-set capacity-profiles
      { owner: tx-sender }
      (merge profile {
        weekly-hours-allocated: (+ (get weekly-hours-allocated profile) hours),
        energy-points-allocated: (+ (get energy-points-allocated profile) energy-points),
        last-updated: stacks-block-height
      })
    )
    
    ;; Update weekly allocation
    (map-set weekly-allocations
      { owner: tx-sender, week-number: week-number }
      {
        total-hours: (+ (get total-hours weekly-alloc) hours),
        total-energy: (+ (get total-energy weekly-alloc) energy-points),
        task-count: (+ (get task-count weekly-alloc) u1)
      }
    )
    
    ;; Add to user allocation index
    (map-set user-allocation-index
      { owner: tx-sender, index: user-alloc-count }
      { allocation-id: new-allocation-id }
    )
    
    ;; Update user allocation count
    (map-set user-allocation-count
      { owner: tx-sender }
      { count: (+ user-alloc-count u1) }
    )
    
    ;; Update global counter
    (var-set allocation-counter new-allocation-id)
    
    (ok new-allocation-id)
  )
)

;; Release capacity from a completed task
(define-public (release-capacity (allocation-id uint))
  (let
    (
      (allocation (unwrap! (get-task-allocation allocation-id) err-not-found))
      (profile (unwrap! (get-capacity-profile tx-sender) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner allocation) tx-sender) err-unauthorized)
    (asserts! (get is-active allocation) err-invalid-value)
    
    ;; Deactivate allocation
    (map-set task-allocations
      { allocation-id: allocation-id }
      (merge allocation { is-active: false })
    )
    
    ;; Release capacity
    (map-set capacity-profiles
      { owner: tx-sender }
      (merge profile {
        weekly-hours-allocated: (- (get weekly-hours-allocated profile) (get hours-allocated allocation)),
        energy-points-allocated: (- (get energy-points-allocated profile) (get energy-points-allocated allocation)),
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Reset weekly allocations (for new week)
(define-public (reset-weekly-capacity)
  (let
    (
      (profile (unwrap! (get-capacity-profile tx-sender) err-not-found))
    )
    ;; Reset allocated values to 0
    (map-set capacity-profiles
      { owner: tx-sender }
      (merge profile {
        weekly-hours-allocated: u0,
        energy-points-allocated: u0,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Adjust capacity profile
(define-public (adjust-capacity (hours-delta int) (energy-delta int))
  (let
    (
      (profile (unwrap! (get-capacity-profile tx-sender) err-not-found))
      (new-hours (if (>= hours-delta 0)
                    (+ (get weekly-hours-available profile) (to-uint hours-delta))
                    (- (get weekly-hours-available profile) (to-uint (* hours-delta -1)))))
      (new-energy (if (>= energy-delta 0)
                     (+ (get energy-points-available profile) (to-uint energy-delta))
                     (- (get energy-points-available profile) (to-uint (* energy-delta -1)))))
    )
    ;; Validate new values
    (asserts! (and (> new-hours u0) (<= new-hours max-weekly-hours)) err-invalid-value)
    (asserts! (and (> new-energy u0) (<= new-energy max-energy-points)) err-invalid-value)
    
    ;; Update profile
    (map-set capacity-profiles
      { owner: tx-sender }
      (merge profile {
        weekly-hours-available: new-hours,
        energy-points-available: new-energy,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; title: capacity-check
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

