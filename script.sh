forge compile

forge build 

forge create TenancyRegistry --interactive 
 

 forge create  TenancyRegistry  --rpc-url http://127.0.0.1:8545


 cast wallet import defaultKey --interactive




 forge script   script/TenancyRegistry.s.sol:DeployFunc  --rpc-url http://127.0.0.1:8545  --account 
 defaultKey --sender ox234234 --broadcast -vvvv 


 forge script ./script/DeployTenancyRegister.s.sol  --rpc-url  http://localhost:8545


 cast --to-base 0x2795b7 dec

  forge script ./script/DeployTenancyRegister.s.sol  --rpc-url  $SEPOLIA_URL --private-key $PRIVATE_KEY --broadcast



forge create  src/TenancyRegistry.sol:TenancyRegistry --rpc-url http://127.0.0.1:8011  --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110 --legacy
 --zksync

 forge create src/TenancyRegistry.sol:TenancyRegistry \
  --rpc-url http://127.0.0.1:8011 \
  --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110 \
  --legacy \
  --zksync \
  --constructor-args 0x36615Cf349d7F6344891B1e7CA7C72883F5dc049 "Tenancy Registry"

  cast wallet address --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110
 

export DEPLOYER=$(cast wallet address --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110)
echo $DEPLOYER

  forge create src/TenancyRegistry.sol:TenancyRegistry \
  --rpc-url http://127.0.0.1:8011 \
  --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110 \
  --zksync \
  --broadcast \
    --constructor-args 0xADMIN_ADDRESS 0xOPERATIONAL_ADDRESS



     forge create src/TenancyRegistry.sol:TenancyRegistry \
  --rpc-url http://127.0.0.1:8011 \
  --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110 \
  --zksync \
  --broadcast \
  --constructor-args $DEPLOYER $DEPLOYER




cast receipt 0xd07e30160ea792db5480243c3deb8260e28e971f528afad4025fcf0523be9a8a \
  --rpc-url http://127.0.0.1:8011                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   