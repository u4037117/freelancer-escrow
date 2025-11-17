
A decentralized escrow system built on Stacks blockchain that enables secure milestone-based payments between clients and freelancers. Funds are locked in the contract and released progressively as work milestones are verified and approved.

## Overview

This smart contract provides a trustless payment mechanism for freelance work where:
- Clients deposit funds into escrow when creating a project
- Work is divided into verifiable milestones with specific payment amounts
- Freelancers submit milestone completions for review
- Clients verify and approve milestones to trigger automated fund releases
- Dispute resolution mechanism protects both parties
- Unused funds can be refunded if projects are cancelled before completion

## Core Features

### Project Management
- Create projects with total budget and milestone structure
- Define multiple milestones with individual payment allocations
- Track project status (active, completed, cancelled, disputed)
- Associate freelancers with specific projects

### Milestone Tracking
- Submit milestone completions with proof of work
- Client verification and approval workflow
- Automatic payment release upon approval
- Milestone status tracking (pending, submitted, approved, rejected)

### Escrow Operations
- Secure fund locking at project creation
- Milestone-based fund distribution
- Automated payment processing
- Refund mechanism for cancelled projects

### Dispute Management
- Either party can raise disputes on milestones
- Dispute resolution by contract owner/arbiter
- Protected fund release based on resolution outcome

## Smart Contract Functions

### Public Functions

**create-project**: Initialize a new project with budget and milestones
**assign-freelancer**: Link a freelancer address to a project
**fund-escrow**: Deposit funds to fully fund the project
**submit-milestone**: Freelancer submits completed milestone
**approve-milestone**: Client approves milestone and releases payment
**reject-milestone**: Client rejects milestone with feedback
**raise-dispute**: Either party escalates a milestone issue
**resolve-dispute**: Arbiter resolves disputed milestone
**cancel-project**: Cancel project and refund remaining funds
**withdraw-payment**: Freelancer claims approved milestone payments

### Read-Only Functions

**get-project**: Retrieve project details
**get-milestone**: Fetch milestone information
**get-project-balance**: Check remaining escrow balance
**get-freelancer-earnings**: View total earned but unclaimed funds
**is-milestone-approved**: Check milestone approval status
**get-dispute-info**: Retrieve dispute details

## Security Features

- Access control: Only authorized parties can perform sensitive operations
- Fund safety: Escrowed funds cannot be manipulated
- State validation: Strict checks on project and milestone status transitions
- Overflow protection: Safe arithmetic operations throughout

## Project Structure

```
freelancer-escrow/
├── contracts/
│   └── escrow-contract.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Development

### Prerequisites
- Clarinet CLI installed
- Node.js for testing

### Setup
```bash
# Clone and navigate to project
cd freelancer-escrow

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage Example

1. **Client creates project**: Defines 3 milestones worth 300, 400, and 300 STX (1000 total)
2. **Client funds escrow**: Deposits 1000 STX to the contract
3. **Freelancer assigned**: Client links freelancer address to project
4. **Milestone 1 completed**: Freelancer submits proof of work
5. **Client approves**: 300 STX released to freelancer
6. **Process repeats**: For milestones 2 and 3
7. **Project completed**: All funds distributed, project marked complete

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Contract Standard**: Escrow pattern with milestone verification
- **Data Storage**: Maps for projects, milestones, balances, disputes

## License

MIT License - Free for commercial and personal use
