import torch
import torch_directml

print("Is PyTorch accessible?", torch.__version__)
print("Is DirectML Available?", torch_directml.is_available())

if torch_directml.is_available():
    dml = torch_directml.device()
    print("Device Name:", torch_directml.device_name(torch_directml.device_id(dml)))
    
    # Test tensor allocation
    tensor = torch.tensor([1.0, 2.0, 3.0]).to(dml)
    print("Test Tensor on AMD GPU:", tensor)
    print("Success: PyTorch can access the AMD GPU via DirectML!")
else:
    print("Failed: DirectML is not available. Please verify /dev/dxg exists and WSL drivers are installed.")
