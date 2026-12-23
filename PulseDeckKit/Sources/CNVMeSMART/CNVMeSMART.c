#if __APPLE__
#include "CNVMeSMART.h"
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/storage/nvme/NVMeSMARTLibExternal.h>

_Static_assert(sizeof(NVMeSMARTData) == PD_NVME_SMART_LOG_SIZE, "SMART log page size");

IOReturn pd_nvme_smart_read(io_service_t service, uint8_t *log) {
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
        (*smart)->Release(smart);
    } else {
        result = kIOReturnUnsupported;
    }
    IODestroyPlugInInterface(plugin);
    return result;
}
#endif
