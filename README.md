
ParcelPay is a decentralized smart contract system built on the Stacks blockchain that enables tokenized remittance for parcels. It provides a secure, transparent, and efficient way to handle postal payments using blockchain technology.

## Features

- **Parcel Registration**: Register parcels with detailed information (sender, recipient, weight, destination)
- **Tokenized Payments**: Lock payments in STX tokens for parcel delivery
- **Delivery Confirmation**: Secure delivery confirmation mechanism
- **Refund System**: Automated refunds for undelivered or cancelled parcels
- **Status Tracking**: Real-time parcel status tracking (pending, in-transit, delivered, cancelled)
- **Operator Management**: Designated postal operators to manage parcel lifecycle
- **Fee Management**: Configurable platform fees and payment calculations
- **Dispute Resolution**: Contract owner can resolve disputed deliveries

## Smart Contract Architecture

### Core Contract: `parcel-pay`

The main contract handles all parcel payment operations including:
- Parcel creation and payment locking
- Delivery confirmation and payment release
- Refund processing
- Status management
- Operator permissions

## Data Structures

### Parcel Information
- Parcel ID (unique identifier)
- Sender address
- Recipient address
- Payment amount (in microSTX)
- Parcel weight (in grams)
- Destination (string)
- Status (pending, in-transit, delivered, cancelled)
- Creation timestamp
- Delivery timestamp (when applicable)

## Key Functions

### Public Functions
- `create-parcel`: Register a new parcel with payment
- `confirm-delivery`: Mark parcel as delivered and release payment
- `request-refund`: Request refund for undelivered parcel
- `update-parcel-status`: Update parcel status (operator only)
- `set-operator`: Add/remove postal operators (owner only)
- `update-platform-fee`: Modify platform fee percentage (owner only)

### Read-Only Functions
- `get-parcel-info`: Retrieve detailed parcel information
- `get-parcel-status`: Check current parcel status
- `get-total-parcels`: Get total number of parcels
- `is-operator`: Check if address is authorized operator
- `calculate-total-cost`: Calculate total cost including fees

## Usage

### Creating a Parcel

```clarity
(contract-call? .parcel-pay create-parcel 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; recipient
    u1000                                          ;; weight in grams
    "New York, USA"                                ;; destination
    u1000000)                                      ;; payment amount in microSTX
```

### Confirming Delivery

```clarity
(contract-call? .parcel-pay confirm-delivery u1)  ;; parcel-id
```

### Checking Parcel Status

```clarity
(contract-call? .parcel-pay get-parcel-info u1)
```

## Security Features

- **Access Control**: Owner-only and operator-only functions
- **Payment Locking**: Funds held securely until delivery confirmation
- **Status Validation**: State machine prevents invalid status transitions
- **Authorization Checks**: Sender/recipient verification for sensitive operations

## Development

### Prerequisites
- Clarinet CLI installed
- Stacks blockchain knowledge
- Clarity language familiarity

### Setup
```bash
cd parcel-pay
clarinet check
clarinet test
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Configuration

The contract includes configurable parameters:
- Platform fee percentage (default: 2%)
- Minimum payment amount validation
- Operator authorization

## Future Enhancements

- Multi-signature delivery confirmation
- Insurance options for high-value parcels
- International shipping integrations
- Automated tracking via oracles
- Reputation system for operators
- Batch parcel processing

## License

MIT License

## Contact

For questions and support, please open an issue in the repository.
