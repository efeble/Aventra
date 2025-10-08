;; Aventra Smart Contract
;; A decentralized adventure quest and bounty system

;; Contract constants
(define-constant GUILD_MASTER tx-sender)
(define-constant ERR_FORBIDDEN (err u100))
(define-constant ERR_QUEST_NOT_FOUND (err u101))
(define-constant ERR_QUEST_ALREADY_ACCEPTED (err u102))
(define-constant ERR_INVALID_STEP (err u103))
(define-constant ERR_INSUFFICIENT_BOUNTY (err u104))
(define-constant ERR_BOUNTY_TAKEN (err u105))
(define-constant ERR_QUEST_INCOMPLETE (err u106))
(define-constant ERR_INVALID_OBJECTIVE (err u107))

;; Data variables
(define-data-var quest-counter uint u0)
(define-data-var total-bounties-paid uint u0)

;; Quest structure
(define-map quests
  { quest-id: uint }
  {
    quest-giver: principal,
    name: (string-ascii 100),
    lore: (string-ascii 500),
    objective-count: uint,
    bounty-gold: uint,
    realm: (string-ascii 50),
    posted-at: uint,
    is-available: bool
  }
)

;; Adventurer progress tracking
(define-map adventurer-quests
  { adventurer: principal, quest-id: uint }
  {
    steps-completed: uint,
    quest-finished: bool,
    finished-at: (optional uint),
    bounty-collected: bool
  }
)

;; Realm categories
(define-map realm-registry
  { realm: (string-ascii 50) }
  { quest-count: uint }
)

;; Adventurer profile
(define-map adventurer-profiles
  { adventurer: principal }
  {
    quests-accepted: uint,
    quests-completed: uint,
    gold-earned: uint,
    registered-at: uint
  }
)

;; Glory rankings
(define-map glory-rankings
  { adventurer: principal }
  {
    glory-points: uint,
    standing: uint,
    updated-at: uint
  }
)

;; Public functions

;; Post a new quest
(define-public (post-quest 
  (name (string-ascii 100))
  (lore (string-ascii 500))
  (objective-count uint)
  (bounty-gold uint)
  (realm (string-ascii 50)))
  (let
    (
      (quest-id (+ (var-get quest-counter) u1))
      (quest-giver tx-sender)
    )
    (asserts! (> objective-count u0) ERR_INVALID_OBJECTIVE)
    (asserts! (> bounty-gold u0) ERR_INSUFFICIENT_BOUNTY)
    
    ;; Transfer bounty to contract
    (try! (stx-transfer? bounty-gold quest-giver (as-contract tx-sender)))
    
    ;; Post quest
    (map-set quests
      { quest-id: quest-id }
      {
        quest-giver: quest-giver,
        name: name,
        lore: lore,
        objective-count: objective-count,
        bounty-gold: bounty-gold,
        realm: realm,
        posted-at: stacks-block-height,
        is-available: true
      }
    )
    
    ;; Update quest counter
    (var-set quest-counter quest-id)
    
    ;; Update realm registry
    (register-realm realm)
    
    ;; Initialize quest-giver profile if needed
    (initialize-adventurer-profile quest-giver)
    
    (ok quest-id)
  )
)

;; Accept a quest
(define-public (accept-quest (quest-id uint))
  (let
    (
      (quest (unwrap! (map-get? quests { quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
      (adventurer tx-sender)
    )
    (asserts! (get is-available quest) ERR_QUEST_NOT_FOUND)
    
    ;; Check if adventurer already accepted
    (match (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id })
      existing-quest ERR_QUEST_ALREADY_ACCEPTED
      (begin
        ;; Create initial quest entry
        (map-set adventurer-quests
          { adventurer: adventurer, quest-id: quest-id }
          {
            steps-completed: u0,
            quest-finished: false,
            finished-at: none,
            bounty-collected: false
          }
        )
        
        ;; Initialize adventurer profile if needed
        (initialize-adventurer-profile adventurer)
        
        ;; Update adventurer quest count
        (increment-quests-accepted adventurer)
        
        (ok true)
      )
    )
  )
)

;; Report progress on quest
(define-public (report-progress (quest-id uint) (steps-taken uint))
  (let
    (
      (quest (unwrap! (map-get? quests { quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
      (adventurer tx-sender)
      (quest-progress (unwrap! (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
    )
    (asserts! (get is-available quest) ERR_QUEST_NOT_FOUND)
    (asserts! (not (get quest-finished quest-progress)) ERR_QUEST_ALREADY_ACCEPTED)
    (asserts! (> steps-taken u0) ERR_INVALID_STEP)
    
    (let
      (
        (updated-steps (+ (get steps-completed quest-progress) steps-taken))
        (objective (get objective-count quest))
        (is-complete (>= updated-steps objective))
      )
      ;; Update progress
      (map-set adventurer-quests
        { adventurer: adventurer, quest-id: quest-id }
        {
          steps-completed: updated-steps,
          quest-finished: is-complete,
          finished-at: (if is-complete (some stacks-block-height) none),
          bounty-collected: false
        }
      )
      
      ;; If complete, update adventurer profile
      (if is-complete
        (begin
          (increment-quests-completed adventurer)
          (update-glory-ranking adventurer)
        )
        true
      )
      
      (ok updated-steps)
    )
  )
)

;; Collect bounty for finished quest
(define-public (collect-bounty (quest-id uint))
  (let
    (
      (quest (unwrap! (map-get? quests { quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
      (adventurer tx-sender)
      (quest-progress (unwrap! (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
    )
    (asserts! (get quest-finished quest-progress) ERR_QUEST_INCOMPLETE)
    (asserts! (not (get bounty-collected quest-progress)) ERR_BOUNTY_TAKEN)
    
    (let
      (
        (bounty-gold (get bounty-gold quest))
      )
      ;; Transfer bounty to adventurer
      (try! (as-contract (stx-transfer? bounty-gold tx-sender adventurer)))
      
      ;; Mark bounty as collected
      (map-set adventurer-quests
        { adventurer: adventurer, quest-id: quest-id }
        (merge quest-progress { bounty-collected: true })
      )
      
      ;; Update adventurer gold earned
      (add-gold-earned adventurer bounty-gold)
      
      ;; Update total bounties paid
      (var-set total-bounties-paid (+ (var-get total-bounties-paid) bounty-gold))
      
      (ok bounty-gold)
    )
  )
)

;; Close quest (only quest-giver can do this)
(define-public (close-quest (quest-id uint))
  (let
    (
      (quest (unwrap! (map-get? quests { quest-id: quest-id }) ERR_QUEST_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get quest-giver quest)) ERR_FORBIDDEN)
    
    (map-set quests
      { quest-id: quest-id }
      (merge quest { is-available: false })
    )
    
    (ok true)
  )
)

;; Private functions

;; Initialize adventurer profile
(define-private (initialize-adventurer-profile (adventurer principal))
  (match (map-get? adventurer-profiles { adventurer: adventurer })
    existing-profile true
    (map-set adventurer-profiles
      { adventurer: adventurer }
      {
        quests-accepted: u0,
        quests-completed: u0,
        gold-earned: u0,
        registered-at: stacks-block-height
      }
    )
  )
)

;; Register realm
(define-private (register-realm (realm (string-ascii 50)))
  (let
    (
      (current-count (default-to u0 (get quest-count (map-get? realm-registry { realm: realm }))))
    )
    (map-set realm-registry
      { realm: realm }
      { quest-count: (+ current-count u1) }
    )
  )
)

;; Increment quests accepted
(define-private (increment-quests-accepted (adventurer principal))
  (let
    (
      (profile (unwrap-panic (map-get? adventurer-profiles { adventurer: adventurer })))
    )
    (map-set adventurer-profiles
      { adventurer: adventurer }
      (merge profile { quests-accepted: (+ (get quests-accepted profile) u1) })
    )
  )
)

;; Increment quests completed
(define-private (increment-quests-completed (adventurer principal))
  (let
    (
      (profile (unwrap-panic (map-get? adventurer-profiles { adventurer: adventurer })))
    )
    (map-set adventurer-profiles
      { adventurer: adventurer }
      (merge profile { quests-completed: (+ (get quests-completed profile) u1) })
    )
  )
)

;; Add gold earned
(define-private (add-gold-earned (adventurer principal) (bounty-gold uint))
  (let
    (
      (profile (unwrap-panic (map-get? adventurer-profiles { adventurer: adventurer })))
    )
    (map-set adventurer-profiles
      { adventurer: adventurer }
      (merge profile { gold-earned: (+ (get gold-earned profile) bounty-gold) })
    )
  )
)

;; Update glory ranking
(define-private (update-glory-ranking (adventurer principal))
  (let
    (
      (profile (unwrap-panic (map-get? adventurer-profiles { adventurer: adventurer })))
      (glory-points (get quests-completed profile))
    )
    (map-set glory-rankings
      { adventurer: adventurer }
      {
        glory-points: glory-points,
        standing: u0,
        updated-at: stacks-block-height
      }
    )
  )
)

;; Read-only functions

;; Get quest details
(define-read-only (get-quest (quest-id uint))
  (map-get? quests { quest-id: quest-id })
)

;; Get adventurer quest progress
(define-read-only (get-adventurer-progress (adventurer principal) (quest-id uint))
  (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id })
)

;; Get adventurer profile
(define-read-only (get-adventurer-profile (adventurer principal))
  (map-get? adventurer-profiles { adventurer: adventurer })
)

;; Get glory ranking
(define-read-only (get-glory-ranking (adventurer principal))
  (map-get? glory-rankings { adventurer: adventurer })
)

;; Get quest counter
(define-read-only (get-quest-counter)
  (var-get quest-counter)
)

;; Get total bounties paid
(define-read-only (get-total-bounties-paid)
  (var-get total-bounties-paid)
)

;; Get realm quest count
(define-read-only (get-realm-info (realm (string-ascii 50)))
  (map-get? realm-registry { realm: realm })
)

;; Check if quest is finished
(define-read-only (is-quest-finished (adventurer principal) (quest-id uint))
  (match (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id })
    quest-progress (get quest-finished quest-progress)
    false
  )
)

;; Get progress percentage
(define-read-only (get-progress-percentage (adventurer principal) (quest-id uint))
  (let
    (
      (quest (unwrap! (map-get? quests { quest-id: quest-id }) (err u0)))
      (quest-progress (unwrap! (map-get? adventurer-quests { adventurer: adventurer, quest-id: quest-id }) (err u0)))
    )
    (ok (/ (* (get steps-completed quest-progress) u100) (get objective-count quest)))
  )
)