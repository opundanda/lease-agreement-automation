# Lease Agreement Automation

## Overview

The Lease Agreement Automation platform is a blockchain-based smart contract solution built on Stacks that automates residential and commercial lease agreements. This decentralized system eliminates manual contract management, ensures automatic enforcement of lease terms, and provides transparent, immutable records of all lease-related transactions.

## Problem Statement

Traditional lease management faces significant challenges:
- Manual contract creation prone to errors and disputes
- Inconsistent enforcement of lease terms
- Difficulty tracking payment histories and violations
- High administrative costs for landlords and property managers
- Lack of transparency in penalty application
- Time-consuming dispute resolution processes

## Solution

This project leverages Clarity smart contracts to create an automated, transparent lease management ecosystem that:
- Stores lease agreements immutably on-chain
- Automatically enforces payment schedules and contract terms
- Applies late fees and penalties programmatically
- Maintains complete audit trails for all lease activities
- Reduces disputes through transparent, automated execution
- Streamlines property management operations

## Architecture

### Smart Contracts

#### 1. Lease Registry (`lease-registry.clar`)
The Lease Registry contract serves as the central repository for all lease agreements:
- **Lease Records**: Stores complete lease agreement details including parties, property info, and terms
- **Lease Status Tracking**: Manages active, expired, terminated, and renewed leases
- **Tenant Management**: Tracks tenant information and lease associations
- **Property Linking**: Associates leases with specific properties
- **Term Management**: Handles lease durations, start/end dates, and renewal options

**Key Features:**
- Create new residential and commercial lease agreements
- Update lease terms with appropriate authorization
- Track multiple leases per property and tenant
- Query lease information by various parameters
- Manage lease lifecycle (active, expired, terminated, renewed)
- Support for both fixed-term and month-to-month leases

#### 2. Penalty Enforcement (`penalty-enforcement.clar`)
The Penalty Enforcement contract handles automated penalty and late fee application:
- **Late Fee Calculation**: Computes late fees based on configurable rates and grace periods
- **Penalty Tracking**: Records all penalties applied with timestamps and reasons
- **Payment Enforcement**: Automatically applies penalties for missed or late payments
- **Violation Management**: Tracks lease violations and associated penalties
- **Grace Period Handling**: Implements configurable grace periods before penalty application

**Key Features:**
- Automated late fee calculation and application
- Configurable penalty rates per lease agreement
- Grace period management (e.g., 5-day grace before late fees)
- Progressive penalty structures for repeated violations
- Penalty waiver system with proper authorization
- Complete penalty history and audit trail
- Payment tracking with penalty reconciliation

## Technical Stack

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet testing framework
- **Version Control**: Git & GitHub

## Benefits

### For Landlords/Property Managers
- Automated rent collection and penalty application
- Reduced administrative overhead
- Transparent tenant payment history
- Consistent enforcement of lease terms
- Lower dispute resolution costs
- Real-time lease status monitoring

### For Tenants
- Clear, immutable lease terms
- Transparent penalty calculations
- Verifiable payment history
- Reduced disputes with landlords
- Automated payment tracking
- Digital access to lease records

### For the System
- Immutable lease agreement records
- Automated contract enforcement
- Reduced human error and bias
- 24/7 autonomous operation
- Complete audit trails
- Blockchain-level security

## Getting Started

### Prerequisites
- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet))
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/opundanda/lease-agreement-automation.git

# Navigate to project directory
cd lease-agreement-automation

# Install dependencies
npm install

# Verify contracts
clarinet check
```

### Running Tests

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/lease-registry_test.ts
```

## Contract Deployment

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## Usage Examples

### Create a Lease Agreement
```clarity
(contract-call? .lease-registry create-lease 
  u10001 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u500000 
  u1704067200 
  u31536000 
  u1)
```

### Apply Late Fee
```clarity
(contract-call? .penalty-enforcement apply-late-fee 
  u10001 
  u500000)
```

### Query Lease Status
```clarity
(contract-call? .lease-registry get-lease-details 
  u10001)
```

## Lease Types Supported

### Residential Leases
- Fixed-term rentals (6 months, 1 year, 2 years, etc.)
- Month-to-month agreements
- Student housing leases
- Sublease arrangements

### Commercial Leases
- Retail space agreements
- Office space leases
- Industrial property leases
- Mixed-use property agreements

## Penalty Structure

### Late Payment Penalties
- Grace period: 5 days after due date
- Base late fee: 5% of rent amount
- Progressive penalties for chronic lateness
- Maximum penalty caps to ensure fairness

### Lease Violation Penalties
- Customizable per lease agreement
- Violation tracking and escalation
- Multiple violation types supported
- Waiver system for exceptional circumstances

## Security Considerations

- All lease modifications require proper authorization
- Tenant and landlord identity verification
- Penalty application requires authorization
- Input validation on all monetary amounts
- Protection against unauthorized lease termination
- Immutable audit trails for all actions
- Access control for sensitive operations

## Future Enhancements

- Integration with payment processors for automated rent collection
- Multi-signature approvals for large commercial leases
- Maintenance request tracking and management
- Security deposit management with automated refunds
- Renewal reminder notifications
- Dispute resolution mechanisms
- Integration with property management platforms
- Analytics dashboard for landlords and property managers

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Commit your changes with clear messages
4. Add tests for new functionality
5. Submit a pull request

## License

This project is licensed under the MIT License.

## Contact

For questions or support, please open an issue in the GitHub repository.

## Disclaimer

This smart contract system is provided as-is for educational and demonstration purposes. Always conduct thorough security audits before deploying to production environments. Ensure compliance with local rental and property laws before implementation. This system does not replace legal advice or formal lease agreements drafted by legal professionals.
