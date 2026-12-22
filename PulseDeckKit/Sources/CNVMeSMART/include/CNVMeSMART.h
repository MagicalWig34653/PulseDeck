// NVMe SMART / health log page through IOKit's NVMeSMARTLib plug-in. A C shim because the
// plug-in is a COM-style interface (function pointer tables, CFUUID macros).
#pragma once
#include <IOKit/IOKitLib.h>
#include <stdint.h>

/// Size of the NVMe SMART / health information log page.
#define PD_NVME_SMART_LOG_SIZE 512

/// Size of the Identify Controller data.
#define PD_NVME_IDENTIFY_SIZE 4096

/// Reads the log page of an `NVMe SMART Capable` service into `log`
/// (`PD_NVME_SMART_LOG_SIZE` bytes) and its Identify Controller data into `identify`
/// (`PD_NVME_IDENTIFY_SIZE` bytes; left untouched if the drive refuses).
/// Returns `kIOReturnSuccess` or the IOKit error of the log read.
IOReturn pd_nvme_smart_read(io_service_t service, uint8_t *log, uint8_t *identify);
