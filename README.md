# Refugee Aid Wallets 🗂️ AidWallet

A blockchain-based smart contract system for managing direct conditional support distribution to refugees and displaced persons.

## Overview

The Refugee Aid Wallets project provides a transparent, secure, and efficient way to distribute humanitarian aid directly to refugees through smart contracts on the Stacks blockchain. This system ensures that aid reaches its intended recipients while maintaining accountability and preventing fraud.

## Key Features

### 🎯 Direct Distribution
- Direct wallet-to-wallet aid distribution
- Elimination of intermediaries and bureaucratic delays
- Real-time transaction tracking and verification

### 🔒 Conditional Support
- Smart contract-based conditional releases
- Verification requirements before fund distribution
- Multi-signature approval mechanisms for large distributions

### 🌍 Transparency & Accountability
- All transactions recorded on the blockchain
- Public audit trail for all aid distributions
- Real-time reporting and analytics

### 👤 Beneficiary Management
- Secure beneficiary registration and identity verification
- Individual wallet management for each refugee
- Support for family unit distributions

## Technical Architecture

The system consists of two main smart contracts:

1. **Aid Distribution Contract** - Manages the core distribution logic, beneficiary registration, and fund allocation
2. **Verification Contract** - Handles identity verification, eligibility checks, and conditional release mechanisms

## Smart Contract Features

### Aid Distribution Contract
- Beneficiary registration and management
- Aid allocation and distribution
- Emergency fund mechanisms
- Distribution history tracking
- Multi-admin support

### Verification Contract
- Identity verification workflows
- Eligibility status management
- Conditional release triggers
- Verification history and audit trails
- Appeal mechanisms

## Use Cases

- **Emergency Relief**: Rapid distribution of emergency funds to displaced persons
- **Monthly Stipends**: Regular monthly support payments to registered refugees
- **Educational Support**: Conditional funds for educational expenses
- **Healthcare Assistance**: Medical expense reimbursements and healthcare support
- **Resettlement Aid**: Support for refugees during resettlement processes

## Security Features

- Multi-signature requirements for large transactions
- Role-based access control
- Emergency pause mechanisms
- Fraud detection and prevention
- Secure beneficiary data handling

## Getting Started

### Prerequisites
- Clarinet CLI
- Stacks Wallet
- Node.js and npm

### Installation
```bash
git clone [repository-url]
cd aidwallet
npm install
```

### Testing
```bash
clarinet check
npm test
```

### Deployment
```bash
clarinet deploy
```

## Documentation

Detailed documentation for each contract and their functions can be found in the respective contract files in the `contracts/` directory.

## Contributing

This project aims to provide humanitarian assistance through blockchain technology. Contributions are welcome from developers, humanitarian organizations, and community members.

## License

This project is open source and available under humanitarian use terms.

## Support

For technical support or humanitarian organization partnerships, please contact the development team.

---

**Built with ❤️ for refugees and displaced persons worldwide**
