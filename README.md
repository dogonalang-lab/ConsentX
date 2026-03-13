ConsentX is a blockchain-based system that digitalizes medical consent rights through NFTs. This smart contract enables healthcare providers to mint, manage, and validate patient consent in a secure, transparent, and immutable manner.

## Features

### Core Functionality
- **Consent NFT Minting**: Healthcare providers can mint unique consent NFTs for patients
- **Consent Management**: Patients can grant, revoke, or update their consent status
- **Consent Validation**: Healthcare providers can verify active consent before procedures
- **Audit Trail**: Immutable record of all consent actions and history
- **Patient Rights**: Patients maintain full control over their consent NFTs

### Key Benefits
- **Digital Enforcement**: Automated consent validation and enforcement
- **Patient Sovereignty**: Patients own and control their consent data
- **Transparency**: All consent actions are recorded on the blockchain
- **Security**: Cryptographic proof of consent validity
- **Compliance**: Assists with healthcare regulatory requirements

## Smart Contract Structure

### Main Contract: `consent-nft`
- Implements SIP-009 NFT trait for consent tokens
- Manages consent metadata and status
- Handles consent granting, revocation, and validation
- Tracks consent history and audit trails

### Core Functions

#### Administrative Functions
- `mint-consent`: Mint new consent NFT for a patient
- `set-contract-owner`: Update contract ownership
- `get-contract-owner`: Retrieve current contract owner

#### Patient Functions
- `grant-consent`: Patient grants consent for specific procedure
- `revoke-consent`: Patient revokes previously granted consent
- `update-consent-metadata`: Update consent details

#### Provider Functions
- `validate-consent`: Check if consent is active and valid
- `get-consent-details`: Retrieve full consent information
- `get-consent-history`: View consent audit trail

#### Query Functions
- `get-token-uri`: Get metadata URI for consent NFT
- `get-owner`: Get owner of specific consent NFT
- `get-last-token-id`: Get the latest minted token ID

## Data Structures

### Consent Metadata
```clarity
{
  patient: principal,
  provider: principal,
  procedure-type: (string-ascii 100),
  granted-at: uint,
  expires-at: uint,
  is-active: bool,
  consent-hash: (buff 32)
}
```

### Consent History Entry
```clarity
{
  action: (string-ascii 20),
  timestamp: uint,
  actor: principal,
  metadata: (optional (string-ascii 500))
}
```

## Usage Examples

### Minting a Consent NFT
```clarity
;; Healthcare provider mints consent NFT for patient
(contract-call? .consent-nft mint-consent 'SP123...PATIENT "Blood Test" u1000 "metadata-hash")
```

### Patient Grants Consent
```clarity
;; Patient grants consent for the procedure
(contract-call? .consent-nft grant-consent u1)
```

### Provider Validates Consent
```clarity
;; Healthcare provider checks if consent is valid
(contract-call? .consent-nft validate-consent u1)
```

### Patient Revokes Consent
```clarity
;; Patient revokes their consent
(contract-call? .consent-nft revoke-consent u1)
```

## Security Considerations

- Only contract owner can mint new consent NFTs
- Only NFT owner (patient) can grant or revoke consent
- Consent validation includes expiry checks
- All actions are logged for audit purposes
- Immutable consent history prevents tampering

## Deployment

1. Deploy the contract to Stacks network
2. Set appropriate contract owner
3. Healthcare providers can begin minting consent NFTs
4. Patients can manage their consent through the interface

## Testing

Run the following commands to test the contract:

```bash
# Check contract syntax
clarinet check

# Run unit tests
clarinet test

# Run integration tests
npm test
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## Support

For support and questions, please open an issue in the GitHub repository.