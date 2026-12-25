# Capture branch only: `-auditVMEditor YES` opens the VM editor with a made-up running machine.
import pathlib, sys

root = pathlib.Path(sys.argv[1]) / "PulseDeck"
window = root / "Features/MainWindow/MainWindowView.swift"
text = window.read_text()
text = text.replace("""        .frame(minWidth: 720, minHeight: 460)
""", """        .frame(minWidth: 720, minHeight: 460)
        .sheet(isPresented: .constant(UserDefaults.standard.bool(forKey: "auditVMEditor"))) {
            VMResourceEditor(machine: VirtualMachineSnapshot(
                id: "colima:default", providerID: "colima", providerName: "Colima", name: "build-vm", state: .running,
                resources: VMResources(cpus: 2, memoryBytes: 4 << 30, diskBytes: 60 << 30),
                capabilities: VMCapabilities(canStop: true, canEditCPUs: true, canEditMemory: true, canEditDisk: true)
            )) { _, _ in }
        }
""", 1)
assert "auditVMEditor" in text
window.write_text("import PulseDeckCore\n" + text)
editor = root / "Features/VirtualMachines/VMResourceEditor.swift"
text = editor.read_text()
old = """        _draft = State(initialValue: VMResourceDraft(
            original: machine.resources,
            capabilities: machine.capabilities,
            hostCPUs: ProcessInfo.processInfo.activeProcessorCount,
            hostMemoryBytes: ProcessInfo.processInfo.physicalMemory
        ))"""
assert old in text
editor.write_text(text.replace(old, """        var changed = VMResourceDraft(
            original: machine.resources,
            capabilities: machine.capabilities,
            hostCPUs: ProcessInfo.processInfo.activeProcessorCount,
            hostMemoryBytes: ProcessInfo.processInfo.physicalMemory
        )
        changed.cpus += 1
        _draft = State(initialValue: changed)"""))
# `-auditInspector YES` opens the Traffic page with its inspector shown.
traffic = root / "Features/Traffic/TrafficView.swift"
text = traffic.read_text()
old = "    @State private var showsInspector = false\n"
assert old in text
traffic.write_text(text.replace(old, "    @State private var showsInspector = UserDefaults.standard.bool(forKey: \"auditInspector\")\n"))
# `-auditQuitSelection YES` selects PulseDeck's own row so the quit shortcut can be pressed.
processes = root / "Features/Processes/ProcessesView.swift"
text = processes.read_text()
old = "            .confirmationDialog(quitTitle"
assert old in text
processes.write_text(text.replace(old, """            .task {
                guard UserDefaults.standard.bool(forKey: "auditQuitSelection") else { return }
                try? await Task.sleep(for: .seconds(6))
                searchText = "PulseDeck"
                if let own = allProcesses.first(where: { $0.name == "PulseDeck" }) { selection = [own.id] }
            }
""" + old, 1))

# `-auditVMList YES` shows two made-up machines; `-auditVMInspector YES` selects the running one.
machines = root / "Features/VirtualMachines/VirtualMachinesView.swift"
text = machines.read_text().replace("appState.latestVMs", "auditVMs")
anchor = "    private var snapshot: VirtualMachinesSnapshot? {"
assert anchor in text
text = text.replace(anchor, """    private var auditVMs: MetricState<VirtualMachinesSnapshot>? {
        guard UserDefaults.standard.bool(forKey: "auditVMList") else { return appState.latestVMs }
        func machine(_ name: String, _ state: VMState) -> VirtualMachineSnapshot {
            VirtualMachineSnapshot(
                id: "colima:" + name, providerID: "colima", providerName: "Colima", name: name, state: state, guestOS: "Linux",
                resources: VMResources(cpus: 2, memoryBytes: 4 << 30, diskBytes: 60 << 30),
                capabilities: VMCapabilities(canStart: true, canStop: true, canRestart: true, canEditCPUs: true, canEditMemory: true, canEditDisk: true)
            )
        }
        return .available(VirtualMachinesSnapshot(
            providers: [VMProviderStatus(id: "colima", name: "Colima", version: "0.8.1", machineCount: 2)],
            machines: [machine("build-vm", .running), machine("test-vm", .stopped)]
        ))
    }

""" + anchor, 1)
anchor = "            .toolbar { toolbarContent }\n"
assert anchor in text
text = text.replace(anchor, anchor + """            .task {
                guard UserDefaults.standard.bool(forKey: "auditVMInspector") else { return }
                try? await Task.sleep(for: .seconds(6))
                selection = ["colima:build-vm"]
                showsInspector = true
            }
""", 1)
machines.write_text(text)
inspector = root / "Features/VirtualMachines/VMInspectorView.swift"
text = inspector.read_text()
anchor = "            .frame(maxWidth: .infinity, alignment: .leading)\n        }\n    }\n\n    private var isMonitorOnly"
assert anchor in text
inspector.write_text(text.replace(anchor, "            .frame(maxWidth: .infinity, alignment: .leading)\n        }\n        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: \"auditBottom\") ? .bottom : .top)\n    }\n\n    private var isMonitorOnly"))

# `-auditInspectorLate YES` opens the Traffic inspector after the page has settled, as a click would.
text = traffic.read_text()
anchor = "            .onChange(of: selection) {\n"
assert anchor in text
traffic.write_text(text.replace(anchor, """            .task {
                guard UserDefaults.standard.bool(forKey: "auditInspectorLate") else { return }
                try? await Task.sleep(for: .seconds(6))
                showsInspector = true
            }
""" + anchor, 1))

# `-auditTrafficSelect YES` selects the first row once flows have arrived, as a click would.
text = traffic.read_text()
assert anchor in text
traffic.write_text(text.replace(anchor, """            .task {
                guard UserDefaults.standard.bool(forKey: "auditTrafficSelect") else { return }
                try? await Task.sleep(for: .seconds(9))
                if let first = model.snapshot.rows.first { selection = [first.id] }
            }
""" + anchor, 1))
