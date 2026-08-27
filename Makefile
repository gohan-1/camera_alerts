-include .env

.PHONY: all test clean deploy fund withdraw help install snapshot format anvil zk-anvil zktest zkbuild

DEFAULT_ANVIL_KEY := 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
DEFAULT_ZKSYNC_LOCAL_KEY := 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110

help:
	@echo "Usage:"
	@echo "  make deploy [ARGS=...]                 - deploy to local anvil (default) or add ARGS=\"--network sepolia\""
	@echo "  make deploy-sepolia                    - deploy TenancyRegistry to Sepolia via ACCOUNT"
	@echo "  make deploy-zk                         - deploy TenancyRegistry to local zkSync node"
	@echo "  make deploy-zk-sepolia                 - deploy TenancyRegistry to zkSync Sepolia"
	@echo "  make fund SENDER_ADDRESS=0x...          - run FundTenancyRegistry script"
	@echo "  make withdraw SENDER_ADDRESS=0x...      - run WithdrawTenancyRegistry script"
	@echo "  make test / zktest / snapshot / format / anvil / zk-anvil"

all: clean remove install update build

# Clean the repo
clean :; forge clean

# Remove modules
remove :
	rm -rf .gitmodules
	rm -rf .git/modules/*
	rm -rf lib
	touch .gitmodules
	git add .
	git commit -m "modules"

install :; forge install cyfrin/foundry-devops@0.2.2 && forge install smartcontractkit/chainlink-brownie-contracts@1.1.1 && forge install foundry-rs/forge-std@v1.8.2

# Update Dependencies
update :; forge update

build :; forge build

zkbuild :; forge build --zksync

test :; forge test

zktest :; foundryup-zksync && forge test --zksync && foundryup

snapshot :; forge snapshot

format :; forge fmt

anvil :; anvil -m 'test test test test test test test test test test test junk' --steps-tracing --block-time 1

zk-anvil :; npx zksync-cli dev start

# ---- Deployment ----

NETWORK_ARGS := --rpc-url http://localhost:8545 --private-key $(DEFAULT_ANVIL_KEY) --broadcast

ifeq ($(findstring --network sepolia,$(ARGS)),--network sepolia)
	NETWORK_ARGS := --rpc-url $(SEPOLIA_RPC_URL) --account $(ACCOUNT) --broadcast --verify --etherscan-api-key $(ETHERSCAN_API_KEY) -vvvv
endif

deploy:
	@forge script script/DeployTenancyRegistry.s.sol:DeployTenancyRegistry $(NETWORK_ARGS)

deploy-sepolia:
	@forge script script/DeployTenancyRegistry.s.sol:DeployTenancyRegistry \
		--rpc-url $(SEPOLIA_RPC_URL) --account $(ACCOUNT) --broadcast --verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY) -vvvv

deploy-sepolia-verify:
	@forge script script/DeployTenancyRegister.s.sol:DeployTenancyRegister   --rpc-url "$SEPOLIA_RPC_URL"   --private-key "$PRIVATE_KEY"   --broadcast   --verify   --etherscan-api-key "$ETHERSCAN_API_KEY"   -vvvv

# As of writing, the Alchemy zkSync RPC URL is not working correctly
deploy-zk:
	forge create src/TenancyRegistry.sol:TenancyRegistry \
		--rpc-url http://127.0.0.1:8011 \
		--private-key $(DEFAULT_ZKSYNC_LOCAL_KEY) \
		--constructor-args $(shell forge create test/mock/MockV3Aggregator.sol:MockV3Aggregator --rpc-url http://127.0.0.1:8011 --private-key $(DEFAULT_ZKSYNC_LOCAL_KEY) --constructor-args 8 200000000000 --legacy --zksync | grep "Deployed to:" | awk '{print $$3}') \
		--legacy --zksync

deploy-zk-sepolia:
	forge create src/TenancyRegistry.sol:TenancyRegistry \
		--rpc-url $(ZKSYNC_SEPOLIA_RPC_URL) \
		--account default \
		--constructor-args 0xfEefF7c3fB57d18C5C6Cdd71e45D2D0b4F9377bF \
		--legacy --zksync --broadcast

# ---- Interactions ----
# For Interactions.s.sol:FundTenancyRegistry / WithdrawTenancyRegistry you must
# pass the sender's address, e.g. `make fund SENDER_ADDRESS=0x1234...`

SENDER_ADDRESS ?=
