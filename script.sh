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
 
//adding wallet address 

export DEPLOYER=$(cast wallet address --private-key 0x7726827caac94a7f9e1b160f7ea819f172f7b6f9d2a97f992c38edeab82d4110)
echo $DEPLOYER

//deploy on zksync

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



  //coverage of how much is tested

  forge coverage --fork-url  $SEPOLIA_URL







cast receipt 0xd07e30160ea792db5480243c3deb8260e28e971f528afad4025fcf0523be9a8a \
  --rpc-url http://127.0.0.1:8011  


//sepolia for testing
forge test --match-test testRegister -vvv --fork-url  $SEPOLIA_URL         


//creating snapshot  to get the gas 

 forge snapshot --match-test test_Register_StoresRecordAsActive

 forge inspect TenancyRegistry storageLayout

╭-------------+---------------------------------------------------------------------------+------+--------+-------+-----------------------------------------╮
| Name        | Type                                                                      | Slot | Offset | Bytes | Contract                                |
+===========================================================================================================================================================+
| _roles      | mapping(bytes32 => struct AccessControl.RoleData)                         | 0    | 0      | 32    | src/TenancyRegistry.sol:TenancyRegistry |
|-------------+---------------------------------------------------------------------------+------+--------+-------+-----------------------------------------|
| records     | mapping(bytes32 => struct TenancyRegistry.Record)                         | 1    | 0      | 32    | src/TenancyRegistry.sol:TenancyRegistry |
|-------------+---------------------------------------------------------------------------+------+--------+-------+-----------------------------------------|
| delegations | mapping(bytes32 => mapping(bytes32 => struct TenancyRegistry.Delegation)) | 2    | 0      | 32    | src/TenancyRegistry.sol:TenancyRegistry |
|-------------+---------------------------------------------------------------------------+------+--------+-------+-----------------------------------------|
| agreements  | mapping(bytes32 => bytes32)                                               | 3    | 0      | 32    | src/TenancyRegistry.sol:TenancyRegistry |

//test only single file
forge test --match-path  ./test/Delegation.t.sol 


0x8C08a02D3465EA60081482a0b1B3ddAc77aCb0B1 
