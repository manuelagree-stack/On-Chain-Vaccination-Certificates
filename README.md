# 💉 On-Chain Vaccination Certificates

> Immutable vaccination proof stored as NFTs on the Stacks blockchain

## 🌟 Overview

This smart contract implements a decentralized vaccination certificate system using Non-Fungible Tokens (NFTs). Each vaccination certificate is permanently stored on-chain, providing tamper-proof verification of vaccination records.

## ✨ Features

- 🛡️ **Immutable Records**: Vaccination certificates stored as NFTs cannot be altered
- 🏥 **Authorized Issuers**: Only certified healthcare providers can issue certificates  
- 🔍 **Instant Verification**: Anyone can verify certificate authenticity
- 📊 **Vaccination History**: Complete vaccination record tracking
- 🚫 **Transfer Restricted**: Certificates cannot be transferred (soul-bound)
- ⏰ **Expiration Support**: Optional expiration dates for certificates

## 🚀 Quick Start

### Prerequisites
- Clarinet installed
- Stacks wallet for testing

### Deployment
```bash
clarinet console
```

## 📋 Contract Functions

### Administrative Functions

#### Add Authorized Issuer
```clarity
(contract-call? .vaccination-certificates add-authorized-issuer 'SP1234...ABCD)
```

#### Remove Authorized Issuer
```clarity
(contract-call? .vaccination-certificates remove-authorized-issuer 'SP1234...ABCD)
```

### Issuing Certificates

#### Issue New Certificate
```clarity
(contract-call? .vaccination-certificates issue-certificate
  'SP2345...BCDE  ;; recipient
  "COVID-19"      ;; vaccine name
  "Pfizer"        ;; manufacturer
  "AB123"         ;; batch number
  u2024001        ;; vaccination date (block height)
  "City Hospital" ;; issuer name
  u1              ;; dose number
  (some u2025001) ;; expiration date (optional)
)
```

### Verification & Queries

#### Verify Certificate
```clarity
(contract-call? .vaccination-certificates verify-certificate u1)
```

#### Get Certificate Data
```clarity
(contract-call? .vaccination-certificates get-certificate-data u1)
```

#### Get Recipient's Certificates
```clarity
(contract-call? .vaccination-certificates get-recipient-certificates 'SP2345...BCDE)
```

#### Get Vaccination History
```clarity
(contract-call? .vaccination-certificates get-vaccination-history 'SP2345...BCDE)
```

#### Count Doses by Vaccine
```clarity
(contract-call? .vaccination-certificates count-doses-by-vaccine 'SP2345...BCDE "COVID-19")
```

## 🔐 Security Features

- **Authorization Control**: Only contract owner can add/remove issuers
- **Transfer Restrictions**: Certificates are soul-bound to recipients
- **Data Validation**: Input validation prevents invalid certificates
- **Immutable Records**: Once issued, certificates cannot be modified

## 📊 Data Structure

Each certificate contains:
- Recipient address
- Vaccine name and manufacturer
- Batch number and dose number
- Vaccination and creation dates
- Issuer information
- Optional expiration date

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## 📄 License

This project is open source and available under the MIT License.

## 🆘 Support

For questions or support, please open an issue in the GitHub repository.

---

Built with ❤️ for transparent and verifiable healthcare records
