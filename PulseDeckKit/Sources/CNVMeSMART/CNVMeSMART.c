#if __APPLE__
#include "CNVMeSMART.h"
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>

_Static_assert(sizeof(NVMeSMARTData) == PD_NVME_SMART_LOG_SIZE, "SMART log page size");
_Static_assert(sizeof(NVMeIdentifyControllerStruct) == PD_NVME_IDENTIFY_SIZE, "Identify data size");

IOReturn pd_nvme_smart_read(io_service_t service, uint8_t *log, uint8_t *identify) {
    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    IOReturn result = IOCreatePlugInInterfaceForService(service, kIONVMeSMARTUserClientTypeID,
                                                        kIOCFPlugInInterfaceID, &plugin, &score);
    if (result != kIOReturnSuccess) return result;
    if (plugin == NULL) return kIOReturnUnsupported;

    IONVMeSMARTInterface **smart = NULL;
    HRESULT query = (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIONVMeSMARTInterfaceID),
                                              (LPVOID *)&smart);
    if (query == S_OK && smart != NULL) {
        result = (*smart)->SMARTReadData(smart, (NVMeSMARTData *)log);
        // Only the temperature limits come from here; a refusal leaves the zeros ("not reported").
        (*smart)->GetIdentifyData(smart, identify, 0);
        (*smart)->Release(smart);
    } else {
        result = kIOReturnUnsupported;
    }
    IODestroyPlugInInterface(plugin);
    return result;
}
#endif
