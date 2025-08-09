# EduLoan: Decentralized Educational Financial Aid Platform

A comprehensive blockchain-based smart contract system built on Stacks that automates the complete student loan lifecycle including application submission, administrative approval, secure fund disbursement, compound interest calculations, flexible repayment processing, automated grace period management, and real-time borrower portfolio analytics.

## Key Features

- **Multi-borrower Support**: Handle multiple students and loan applications
- **Automated Interest Accrual**: Real-time compound interest calculations
- **Transparent Loan Tracking**: Complete visibility into loan status and payments
- **Role-based Access Control**: Secure administrator and student permissions
- **Comprehensive Financial Reporting**: Portfolio analytics and outstanding balance calculations
- **Grace Period Management**: Automatic 180-day grace period after disbursement
- **Flexible Repayment Processing**: Support for partial and full payments

## Architecture Overview

The smart contract implements a complete loan management system with the following core components:

- **Application Management**: Students can submit loan applications with custom terms
- **Administrative Approval**: Platform administrators review and approve applications
- **Fund Disbursement**: Secure transfer of approved loan amounts to students
- **Repayment Processing**: Automated payment processing with balance tracking
- **Portfolio Analytics**: Real-time borrower portfolio and loan status reporting

## Contract Constants

### Platform Configuration
- **Maximum Loan Duration**: 240 months (20 years)
- **Maximum Annual Interest Rate**: 100% (10,000 basis points)
- **Student Grace Period**: 180 days post-disbursement
- **Blockchain Blocks Per Day**: 144 (Stacks network)

### Error Codes
| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-ACCESS-DENIED | Unauthorized access attempt |
| 101 | ERR-INVALID-LOAN-AMOUNT | Invalid loan amount specified |
| 102 | ERR-INVALID-REPAYMENT-DURATION | Invalid repayment period |
| 103 | ERR-LOAN-RECORD-NOT-FOUND | Loan record does not exist |
| 104 | ERR-LOAN-ALREADY-PROCESSED | Loan has already been processed |
| 105 | ERR-DISBURSEMENT-NOT-AUTHORIZED | Disbursement not authorized |
| 106 | ERR-INSUFFICIENT-PLATFORM-FUNDS | Insufficient contract funds |
| 107 | ERR-FUNDS-ALREADY-DISTRIBUTED | Funds already disbursed |
| 108 | ERR-LOAN-COMPLETELY-SETTLED | Loan is fully paid |
| 109 | ERR-INVALID-INTEREST-RATE | Invalid interest rate |
| 110 | ERR-INVALID-WALLET-ADDRESS | Invalid wallet address |
| 111 | ERR-INVALID-LOAN-REFERENCE | Invalid loan reference ID |

## Core Functions

### Administrative Functions

#### `update-platform-administrator`
```clarity
(update-platform-administrator (new-admin-wallet principal))
```
Updates the platform administrator address.
- **Access**: Administrator only
- **Parameters**: `new-admin-wallet` - New administrator principal address
- **Returns**: `(ok true)` on success

#### `authorize-student-loan`
```clarity
(authorize-student-loan (loan-reference-id uint))
```
Approves a pending loan application.
- **Access**: Administrator only
- **Parameters**: `loan-reference-id` - Unique loan identifier
- **Returns**: `(ok true)` on success

#### `execute-loan-fund-transfer`
```clarity
(execute-loan-fund-transfer (loan-reference-id uint))
```
Disburses approved loan funds to student wallet.
- **Access**: Administrator only
- **Parameters**: `loan-reference-id` - Unique loan identifier
- **Returns**: `(ok true)` on success

### Student Functions

#### `submit-educational-loan-application`
```clarity
(submit-educational-loan-application (requested-amount-ustx uint) (desired-repayment-months uint) (proposed-interest-rate-bps uint))
```
Submits a new loan application.
- **Access**: Any user
- **Parameters**:
  - `requested-amount-ustx` - Loan amount in microSTX
  - `desired-repayment-months` - Repayment period (1-240 months)
  - `proposed-interest-rate-bps` - Interest rate in basis points (0-10000)
- **Returns**: `(ok loan-id)` - New loan reference ID

#### `process-student-loan-payment`
```clarity
(process-student-loan-payment (loan-reference-id uint) (payment-amount-ustx uint))
```
Processes a loan payment from the borrower.
- **Access**: Loan owner only
- **Parameters**:
  - `loan-reference-id` - Unique loan identifier
  - `payment-amount-ustx` - Payment amount in microSTX
- **Returns**: `(ok true)` on success

### Read-Only Functions

#### `retrieve-loan-details-by-id`
```clarity
(retrieve-loan-details-by-id (loan-reference-id uint))
```
Retrieves complete loan information by ID.
- **Returns**: Optional loan record with all details

#### `compute-outstanding-loan-balance`
```clarity
(compute-outstanding-loan-balance (loan-reference-id uint))
```
Calculates current outstanding balance including accrued interest.
- **Returns**: `(ok balance)` - Current balance in microSTX

#### `compile-borrower-loan-portfolio`
```clarity
(compile-borrower-loan-portfolio (student-address principal))
```
Returns list of all loan IDs owned by a specific borrower.
- **Returns**: List of loan reference IDs

#### `get-platform-administrator-address`
```clarity
(get-platform-administrator-address)
```
Returns the current platform administrator address.

#### `get-current-application-counter`
```clarity
(get-current-application-counter)
```
Returns the next loan application ID to be assigned.

## Loan Lifecycle

### 1. Application Submission
Students submit loan applications with:
- Requested loan amount
- Desired repayment period
- Proposed interest rate

### 2. Administrative Review
Platform administrator reviews and approves/rejects applications.

### 3. Fund Disbursement
Approved loans are disbursed to student wallets with automatic grace period activation.

### 4. Grace Period
180-day grace period begins after disbursement before repayment starts.

### 5. Repayment Processing
Students make payments which are tracked and applied to outstanding balance.

### 6. Loan Completion
Loans are marked as "PAID" when cumulative payments meet or exceed principal amount.

## Integration Guide

### Deploying the Contract

```bash
# Deploy to Stacks testnet
clarinet deploy --network testnet

# Deploy to Stacks mainnet
clarinet deploy --network mainnet
```

### Interacting with the Contract

#### Submit a Loan Application
```javascript
import { makeContractCall } from '@stacks/transactions';

const txOptions = {
  contractAddress: 'SP1234567890...',
  contractName: 'eduloan',
  functionName: 'submit-educational-loan-application',
  functionArgs: [
    uintCV(1000000), // 1 STX in microSTX
    uintCV(60),      // 60 months
    uintCV(500)      // 5% interest rate (500 basis points)
  ],
  // ... other transaction options
};

await makeContractCall(txOptions);
```

#### Make a Loan Payment
```javascript
const paymentTx = {
  contractAddress: 'SP1234567890...',
  contractName: 'eduloan',
  functionName: 'process-student-loan-payment',
  functionArgs: [
    uintCV(1),      // Loan ID
    uintCV(100000)  // Payment amount in microSTX
  ],
  // ... other transaction options
};

await makeContractCall(paymentTx);
```

## Security Considerations

- **Access Control**: Functions are protected by role-based permissions
- **Input Validation**: All inputs are validated against defined constraints
- **Overflow Protection**: Mathematical operations use safe arithmetic
- **State Consistency**: Loan states are carefully managed to prevent inconsistencies

## Testing

The contract includes comprehensive error handling and validation. Test cases should cover:

- Application submission with various parameters
- Administrative approval workflows
- Fund disbursement scenarios
- Payment processing with edge cases
- Interest calculation accuracy
- Access control enforcement

## Interest Calculation

Interest is calculated using compound interest based on:
- Principal amount remaining after payments
- Annual interest rate in basis points
- Time elapsed since disbursement in days

Formula: `Interest = (Principal × Rate × Days) / (10000 × 365)`

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests
4. Submit a pull request