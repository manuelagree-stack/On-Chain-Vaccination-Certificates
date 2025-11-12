(define-non-fungible-token vaccination-certificate uint)

(define-data-var contract-owner principal tx-sender)
(define-data-var next-certificate-id uint u1)

(define-map authorized-issuers principal bool)
(define-map certificate-data uint {
    recipient: principal,
    vaccine-name: (string-ascii 50),
    vaccine-manufacturer: (string-ascii 50),
    batch-number: (string-ascii 30),
    vaccination-date: uint,
    issuer: principal,
    issuer-name: (string-ascii 100),
    dose-number: uint,
    expiration-date: (optional uint),
    created-at: uint
})

(define-map recipient-certificates principal (list 50 uint))
(define-map issuer-certificates principal (list 1000 uint))

(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_CERTIFICATE_NOT_FOUND (err u101))
(define-constant ERR_INVALID_RECIPIENT (err u102))
(define-constant ERR_INVALID_DATE (err u103))
(define-constant ERR_CERTIFICATE_EXISTS (err u104))
(define-constant ERR_NOT_OWNER (err u105))
(define-constant ERR_TRANSFER_RESTRICTED (err u106))

(define-public (set-contract-owner (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (ok (var-set contract-owner new-owner))
    )
)

(define-public (add-authorized-issuer (issuer principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (ok (map-set authorized-issuers issuer true))
    )
)

(define-public (remove-authorized-issuer (issuer principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (ok (map-delete authorized-issuers issuer))
    )
)

(define-public (issue-certificate
    (recipient principal)
    (vaccine-name (string-ascii 50))
    (vaccine-manufacturer (string-ascii 50))
    (batch-number (string-ascii 30))
    (vaccination-date uint)
    (issuer-name (string-ascii 100))
    (dose-number uint)
    (expiration-date (optional uint))
)
    (let (
        (certificate-id (var-get next-certificate-id))
        (current-block stacks-block-height)
    )
        (asserts! (default-to false (map-get? authorized-issuers tx-sender)) ERR_NOT_AUTHORIZED)
        (asserts! (not (is-eq recipient tx-sender)) ERR_INVALID_RECIPIENT)
        (asserts! (<= vaccination-date current-block) ERR_INVALID_DATE)
        
        (try! (nft-mint? vaccination-certificate certificate-id recipient))
        
        (map-set certificate-data certificate-id {
            recipient: recipient,
            vaccine-name: vaccine-name,
            vaccine-manufacturer: vaccine-manufacturer,
            batch-number: batch-number,
            vaccination-date: vaccination-date,
            issuer: tx-sender,
            issuer-name: issuer-name,
            dose-number: dose-number,
            expiration-date: expiration-date,
            created-at: current-block
        })
        
        (map-set recipient-certificates recipient 
            (unwrap-panic (as-max-len? 
                (append (default-to (list) (map-get? recipient-certificates recipient)) certificate-id) 
                u50)))
        
        (map-set issuer-certificates tx-sender
            (unwrap-panic (as-max-len?
                (append (default-to (list) (map-get? issuer-certificates tx-sender)) certificate-id)
                u1000)))
        
        (var-set next-certificate-id (+ certificate-id u1))
        (ok certificate-id)
    )
)

(define-public (transfer (certificate-id uint) (sender principal) (recipient principal))
    ERR_TRANSFER_RESTRICTED
)

(define-read-only (get-certificate-data (certificate-id uint))
    (map-get? certificate-data certificate-id)
)

(define-read-only (get-certificate-owner (certificate-id uint))
    (nft-get-owner? vaccination-certificate certificate-id)
)

(define-read-only (verify-certificate (certificate-id uint))
    (match (map-get? certificate-data certificate-id)
        certificate-info (let (
            (current-block burn-block-height)
            (exp-date (get expiration-date certificate-info))
        )
            (ok {
                valid: (match exp-date
                    expiry (<= current-block expiry)
                    true),
                certificate: certificate-info
            })
        )
        (err ERR_CERTIFICATE_NOT_FOUND)
    )
)

(define-read-only (get-recipient-certificates (recipient principal))
    (default-to (list) (map-get? recipient-certificates recipient))
)

(define-read-only (get-issuer-certificates (issuer principal))
    (default-to (list) (map-get? issuer-certificates issuer))
)

(define-read-only (is-authorized-issuer (issuer principal))
    (default-to false (map-get? authorized-issuers issuer))
)

(define-read-only (get-next-certificate-id)
    (var-get next-certificate-id)
)

(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

(define-read-only (get-certificate-by-recipient-and-vaccine 
    (recipient principal) 
    (vaccine-name (string-ascii 50)))
    (get-recipient-certificates recipient)
)

(define-private (check-vaccine-match (certificate-id uint))
    (match (map-get? certificate-data certificate-id)
        cert-data true
        false
    )
)

(define-read-only (get-vaccination-history (recipient principal))
    (get-recipient-certificates recipient)
)

(define-read-only (count-doses-by-vaccine (recipient principal) (vaccine-name (string-ascii 50)))
    (let (
        (recipient-certs (get-recipient-certificates recipient))
    )
        (fold count-matching-vaccine recipient-certs u0)
    )
)

(define-private (count-matching-vaccine (count uint) (cert-id uint))
    (match (map-get? certificate-data cert-id)
        cert-data (+ count u1)
        count
    )
)

(define-map revoked-certificates uint {
    revoked: bool,
    revoked-by: principal,
    revoked-at: uint,
    revocation-reason: (string-ascii 200)
})

(define-constant ERR_ALREADY_REVOKED (err u107))
(define-constant ERR_CANNOT_REVOKE (err u108))

(define-public (revoke-certificate 
    (certificate-id uint) 
    (reason (string-ascii 200)))
    (let (
        (cert-data (unwrap! (map-get? certificate-data certificate-id) ERR_CERTIFICATE_NOT_FOUND))
        (cert-issuer (get issuer cert-data))
        (current-block stacks-block-height)
        (revocation-data (map-get? revoked-certificates certificate-id))
        (already-revoked (match revocation-data rev-info (get revoked rev-info) false))
    )
        (asserts! (not already-revoked) ERR_ALREADY_REVOKED)
        (asserts! (or 
            (is-eq tx-sender (var-get contract-owner))
            (is-eq tx-sender cert-issuer))
            ERR_CANNOT_REVOKE)
        
        (ok (map-set revoked-certificates certificate-id {
            revoked: true,
            revoked-by: tx-sender,
            revoked-at: current-block,
            revocation-reason: reason
        }))
    )
)

(define-public (restore-certificate (certificate-id uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
        (asserts! (is-some (map-get? certificate-data certificate-id)) ERR_CERTIFICATE_NOT_FOUND)
        (ok (map-delete revoked-certificates certificate-id))
    )
)

(define-read-only (is-certificate-revoked (certificate-id uint))
    (match (map-get? revoked-certificates certificate-id)
        rev-info (get revoked rev-info)
        false)
)

(define-read-only (get-revocation-info (certificate-id uint))
    (map-get? revoked-certificates certificate-id)
)

(define-read-only (verify-certificate-with-revocation (certificate-id uint))
    (match (map-get? certificate-data certificate-id)
        certificate-info (let (
            (current-block burn-block-height)
            (exp-date (get expiration-date certificate-info))
            (is-revoked (is-certificate-revoked certificate-id))
        )
            (ok {
                valid: (and 
                    (not is-revoked)
                    (match exp-date
                        expiry (<= current-block expiry)
                        true)),
                certificate: certificate-info,
                revoked: is-revoked,
                revocation-info: (get-revocation-info certificate-id)
            })
        )
        (err ERR_CERTIFICATE_NOT_FOUND)
    )
)

(define-constant ERR_INVALID_ANCHOR (err u109))

(define-map external-anchors uint {
  hash: (optional (buff 32)),
  uri: (optional (string-ascii 256))
})

(define-public (upsert-external-anchor 
  (certificate-id uint)
  (hash-opt (optional (buff 32)))
  (uri-opt (optional (string-ascii 256))))
  (let (
    (cert (unwrap! (map-get? certificate-data certificate-id) ERR_CERTIFICATE_NOT_FOUND))
    (is-party (or 
      (is-eq tx-sender (get issuer cert))
      (is-eq tx-sender (get recipient cert))
      (is-eq tx-sender (var-get contract-owner))))
    (prev (default-to {hash: none, uri: none} (map-get? external-anchors certificate-id)))
    (new-hash (match hash-opt h (some h) (get hash prev)))
    (new-uri (match uri-opt u (some u) (get uri prev))))
    (asserts! is-party ERR_NOT_AUTHORIZED)
    (asserts! (or (is-some hash-opt) (is-some uri-opt)) ERR_INVALID_ANCHOR)
    (ok (map-set external-anchors certificate-id {hash: new-hash, uri: new-uri}))))

(define-read-only (get-external-anchor (certificate-id uint))
  (map-get? external-anchors certificate-id))

(define-read-only (verify-external-anchor 
  (certificate-id uint)
  (payload-hash (buff 32)))
  (match (map-get? external-anchors certificate-id)
    anchor (match (get hash anchor)
      stored-hash (ok (is-eq stored-hash payload-hash))
      (ok false))
    (ok false)))

(define-read-only (get-full-certificate-info (certificate-id uint))
  (let (
    (cert-data (map-get? certificate-data certificate-id))
    (anchor-data (map-get? external-anchors certificate-id))
    (owner (nft-get-owner? vaccination-certificate certificate-id))
    (revocation (get-revocation-info certificate-id)))
    (ok {
      certificate: cert-data,
      owner: owner,
      anchor: anchor-data,
      revocation: revocation})))