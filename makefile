# Makefile for Multi-Signature Wallet Project

# Default target
all: build

# Compile the contracts
build:
	forge build

# Run all tests (verbose)
test:
	forge test -vvv

# Run a specific test by name
# Example: make match test=testAddOrRemoveOwner
match:
	forge test --match-test $(test) -vvvv

# Check gas report
gas:
	forge test --gas-report

# Run coverage and show only main source files
coverage:
	forge coverage --report summary | grep "src/"

# Format all files
fmt:
	forge fmt

# Clean cache and artifacts
clean:
	forge clean

# Deploy script
deploy:
	forge script script/DeployMultiSignatureWallet.s.sol --broadcast --rpc-url $(RPC_URL) --private-key $(PRIVATE_KEY)

# Anvil local node
anvil:
	anvil

# Help
help:
	@echo "Makefile Commands:"
	@echo "  make build      - Compile contracts"
	@echo "  make test       - Run all tests"
	@echo "  make match test=testName - Run a specific test"
	@echo "  make gas        - Run gas report"
	@echo "  make coverage   - Run coverage (summary for src/)"
	@echo "  make fmt        - Format code"
	@echo "  make clean      - Clean build cache"
	@echo "  make deploy     - Deploy contract"
	@echo "  make anvil      - Start local anvil node"

