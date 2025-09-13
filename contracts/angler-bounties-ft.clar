;; angler-bounties-ft.clar
;; This contract establishes a bounty system for conservation efforts, such as
;; removing invasive species. Bounties are posted by authorized organizations
;; and paid out in a custom fungible token, '$CONSERVE'.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Constants and Contract Owner
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED u101)
(define-constant ERR_BOUNTY_NOT_FOUND u102)
(define-constant ERR_BOUNTY_NOT_ACTIVE u103)
(define-constant ERR_INSUFFICIENT_FUNDS u104)
(define-constant ERR_ALREADY_CLAIMED u105)
(define-constant ERR_INVALID_URI u106)
(define-constant ERR_ORG_NOT_REGISTERED u107)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Fungible Token Definition
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-fungible-token CONSERVE)

;; Total supply can be minted by the contract owner for distribution to orgs.
(define-data-var total-supply uint u100000000000000) ;; 1M tokens with 6 decimals

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Data Storage
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Map of registered conservation organizations authorized to post bounties.
(define-map registered-orgs principal bool)

;; Bounty structure
(define-map bounties uint {
  creator-org: principal,
  reward-amount: uint,
  target-species: (string-ascii 40),
  is-active: bool,
  details-uri: (string-ascii 128)
})

;; Map to track claims to prevent double-spending.
;; The key is the bounty ID, and the value maps a proof URI to the claimant's principal.
(define-map bounty-claims uint (map (string-ascii 128) principal))

(define-data-var last-bounty-id uint u0)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Administrative Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; --- Initial Token Mint ---
;; Contract owner can mint the initial supply to their wallet for distribution.
(define-public (mint-initial-supply)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ft-mint? CONSERVE (var-get total-supply) CONTRACT_OWNER)
  )
)

;; --- Register an Organization ---
;; Contract owner can authorize an organization to post bounties.
(define-public (register-org (org principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ok (map-set registered-orgs org true))
  )
)

;; --- Unregister an Organization ---
(define-public (unregister-org (org principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ok (map-delete registered-orgs org))
  )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Public Bounty Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; --- Post a new Bounty ---
;; A registered organization can post a new bounty.
;; The organization must have enough $CONSERVE tokens to fund it.
(define-public (post-bounty (reward-amount uint) (target-species (string-ascii 40)) (details-uri (string-ascii 128)))
  (let ((org tx-sender))
    (asserts! (is-some (map-get? registered-orgs org)) (err ERR_ORG_NOT_REGISTERED))
    (asserts! (>= (ft-get-balance CONSERVE org) reward-amount) (err ERR_INSUFFICIENT_FUNDS))
    (asserts! (> (len details-uri) u0) (err ERR_INVALID_URI))

    ;; Lock the funds in the contract
    (try! (ft-transfer? CONSERVE reward-amount org (as-contract tx-sender)))

    (let ((bounty-id (+ u1 (var-get last-bounty-id))))
      (map-set bounties bounty-id {
        creator-org: org,
        reward-amount: reward-amount,
        target-species: target-species,
        is-active: true,
        details-uri: details-uri
      })
      (var-set last-bounty-id bounty-id)
      (print { message: "bounty posted", id: bounty-id })
      (ok bounty-id)
    )
  )
)

;; --- Claim a Bounty ---
;; An angler/hunter submits a proof-of-catch URI to claim a single instance of a bounty.
(define-public (claim-bounty (bounty-id uint) (proof-uri (string-ascii 128)))
  (let ((bounty (unwrap! (map-get? bounties bounty-id) (err ERR_BOUNTY_NOT_FOUND)))
        (claimant tx-sender))

    (asserts! (get is-active bounty) (err ERR_BOUNTY_NOT_ACTIVE))
    (asserts! (> (len proof-uri) u0) (err ERR_INVALID_URI))

    (let ((claims (map-get? bounty-claims bounty-id)))
      ;; Check if this specific proof URI has already been claimed for this bounty
      (asserts! (is-none (and (is-some claims) (map-get? (unwrap-panic claims) proof-uri))) (err ERR_ALREADY_CLAIMED))

      ;; Record the claim
      (map-set bounty-claims bounty-id
        (merge (default-to {} claims) { proof-uri: claimant }))

      ;; Payout the reward
      (as-contract (try! (ft-transfer? CONSERVE (get reward-amount bounty) tx-sender claimant)))

      (print { message: "bounty claimed", id: bounty-id, claimant: claimant })
      (ok true)
    )
  )
)

;; --- Deactivate a Bounty ---
;; The creating organization can deactivate a bounty and reclaim the funds.
;; This can be used if a bounty is no longer needed.
(define-public (deactivate-bounty (bounty-id uint))
  (let ((bounty (unwrap! (map-get? bounties bounty-id) (err ERR_BOUNTY_NOT_FOUND))))
    (asserts! (is-eq tx-sender (get creator-org bounty)) (err ERR_NOT_AUTHORIZED))
    (asserts! (get is-active bounty) (err ERR_BOUNTY_NOT_ACTIVE))

    ;; Reclaim the funds
    (as-contract (try! (ft-transfer? CONSERVE (get reward-amount bounty) tx-sender (get creator-org bounty))))

    (map-set bounties bounty-id (merge bounty { is-active: false }))
    (print { message: "bounty deactivated", id: bounty-id })
    (ok true)
  )
)


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Read-Only Functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-bounty-details (bounty-id uint))
  (map-get? bounties bounty-id)
)

(define-read-only (get-claim (bounty-id uint) (proof-uri (string-ascii 128)))
  (match (map-get? bounty-claims bounty-id)
    claims-map (map-get? claims-map proof-uri)
    (none)
  )
)

(define-read-only (get-conserve-balance (who principal))
  (ft-get-balance CONSERVE who)
)

(define-read-only (get-conserve-total-supply)
  (ft-get-total-supply CONSERVE)
)

(define-read-only (is-org-registered (who principal))
  (is-some (map-get? registered-orgs who))
)