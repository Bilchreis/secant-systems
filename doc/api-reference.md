# Secant Systems v0.1.0 - API Reference

## Modules

- [HZB.Systems.Logo](HZB.Systems.Logo.md): The logos of the systems: the small drawing that stands for a system in the
service's lists (the optional `thumbnail/1` of a definition), one
function component per system, named like it.

- nodebook systems
  - [HZB.Systems.FTIRGasAnalyzer](HZB.Systems.FTIRGasAnalyzer.md): nodebook's `FTIRGasAnalyzer:0`: the concentrations quantified by an FTIR
(`concentration`) and, optionally, its raw spectrum (`spectrum`).
  - [HZB.Systems.FlowCalibration](HZB.Systems.FlowCalibration.md): nodebook's `FlowCalibration:0`: an automated calibration of flow
controllers, and of others such as a heating, against a reference that
measures the same quantity (`calibration`). `go` calibrates the `_device`
at its `_targets`; the device decides which reference is used. `value`
holds the result: the reference's measurement at each target and the
coefficients fitted to them.
  - [HZB.Systems.GasChromatograph](HZB.Systems.GasChromatograph.md): nodebook's `GasChromatograph:0`: a (micro) gas chromatograph whose
acquisition (`concentration`) yields one concentration per compound of
`_peak_list` per run.

  - [HZB.Systems.GasFlowCalibrator](HZB.Systems.GasFlowCalibrator.md): nodebook's `GasFlowCalibrator:0`: a reference flow meter (`flow`, an
`Acquisition`) that measures a flow on `go`.

  - [HZB.Systems.GasMixture](HZB.Systems.GasMixture.md): nodebook's `GasMixture:0`: a gas mixture made by a group of flow
controllers, set as a composition and a total flow (`composition`), and
optionally chosen from stored mixtures (`preset`).
  - [HZB.Systems.GasRouting](HZB.Systems.GasRouting.md): nodebook's `GasRouting:0`: the operation mode of a gas supply per domain,
one enum member of the `value`/`target` struct per domain (`operation`).
  - [HZB.Systems.MassFlowController](HZB.Systems.MassFlowController.md): nodebook's `MassFlowController:0`: one regulated gas flow (`flow`), with
its gas (`_gastype`, selected by `_gastype_select`) and control valve.
The role (`HZB.Systems.MassFlowController.Flow`) gives the flow module a
dashboard card with its gas and a plot with the valve opening.
  - [HZB.Systems.MassSpectrometer](HZB.Systems.MassSpectrometer.md): nodebook's `MassSpectrometer:0`: a mass spectrometer whose acquisition
(`spectrum`) records a spectrum against `_mass` on `go`.
  - [HZB.Systems.PotentiostatChannel](HZB.Systems.PotentiostatChannel.md): nodebook's `PotentiostatChannel:0`: one channel of a potentiostat. A
queue of techniques (`queue`, an `AcquisitionController`) records the
channels `t`, `potential`, `current`, `cycle`, `sequence` and optionally
`frequency`; two monitors show the present potential and current.
The cell's plots show the recorded potential and current while the queue
runs and the monitors otherwise, or either as the user fixes it
(`HZB.Systems.PotentiostatChannel.CellPlots`): on some potentiostats the
monitors do not read all the time while a technique runs.
  - [HZB.Systems.PressureController](HZB.Systems.PressureController.md): nodebook's `PressureController:0`: one regulated gas pressure (`pressure`).
  - [HZB.Systems.PressureSensor](HZB.Systems.PressureSensor.md): nodebook's `PressureSensor:0`: A pressure gauge or transducer (`pressure`).
  - [HZB.Systems.SampleChanger](HZB.Systems.SampleChanger.md): nodebook's `SampleChanger:0`: a storage of numbered slots (`storage`), the
measurement position (`position`, mounted by setting `target` to a sample
ID) and, optionally, the robot that moves the samples (`robot`).
  - [HZB.Systems.TemperatureController](HZB.Systems.TemperatureController.md): nodebook's `TemperatureController:0`: one regulated temperature (`temperature`).
  - [HZB.Systems.TemperatureSensor](HZB.Systems.TemperatureSensor.md): nodebook's `TemperatureSensor:0`: A temperature sensor (`temperature`).
  - [HZB.Systems.ValveManifold](HZB.Systems.ValveManifold.md): nodebook's `ValveManifold:0`: on/off valves switched together, one member
of the `value`/`target` struct per valve (`valves`).

- ROCK-IT systems
  - [HZB.Systems.ReactorCell](HZB.Systems.ReactorCell.md): ROCK-IT's `ReactorCell:0`: the heated flow reactor cell, a system of
systems: its temperature controller (`heating`), the temperature at the
sample (`sample_temperature`), and the pressures before and after the cell
(`inlet_pressure`, `outlet_pressure`).

  - [HZB.Systems.RockitAbstractionLayer](HZB.Systems.RockitAbstractionLayer.md): ROCK-IT's `RockitAbstractionLayer:0`: the abstraction layer over the gas
dosing, a system of systems: the gas operation modes (`gas_operation`, a
`RockitGasRouting`), and for each of the MFC groups its gas mixture
(`mfc_group_<n>`). Groups 1 to 3 are required; group 4, the FTIR
dilution, is there only in a setup that has its MFC. One `calibration` (a
`FlowCalibration`) calibrates the MFCs of groups 1 and 2 and the heating;
the view does without it, for nodes from before it, which had a
calibration per group. The reactor's
heating (`heating`, a `TemperatureController`), the temperature at the
sample (`sample_temperature`, a `TemperatureSensor`), the pressure in the
reactor (`reactor_pressure`, a `PressureSensor`), the sample changer
(`sample_changer`) and the gas analysis (`gas_analysis`, a
`RockitGasAnalysis`, each of its analyzers by itself) are optional: a
setup may be without them.
  - [HZB.Systems.RockitAbstractionLayer.Overview](HZB.Systems.RockitAbstractionLayer.Overview.md): The gas operation of the ROCK-IT setup as one drawing, at the level of the
abstraction layer: the MFC groups with their mixtures on the left,
and the way the operation modes (`gas_operation`, a `RockitGasRouting`)
lead their gas: gas supply 1 and 2 to the reactor side or to the exhaust,
through the reactor or past it, through the flow calibrator, and on to the
pump, the ambient exhaust or the FTIR; below them the MS dilution and the
FTIR dilution (1750 × 640).
  - [HZB.Systems.RockitGasAnalysis](HZB.Systems.RockitGasAnalysis.md): ROCK-IT's `RockitGasAnalysis:0`: the gas analyzers, a system of systems:
a mass spectrometer, a micro gas chromatograph and an FTIR. Every part is
required.

  - [HZB.Systems.RockitGasAnalysis.Plots](HZB.Systems.RockitGasAnalysis.Plots.md): The plots of the gas analyzers of a `RockitGasAnalysis`, one at a time:
the mass spectrometer's spectrum, the gas chromatograph's
concentrations, the FTIR's concentrations and its spectrum. A tab for
each of them the setup has (each analyzer is optional), and the status of
the analyzer shown beside them.
  - [HZB.Systems.RockitGasDosing](HZB.Systems.RockitGasDosing.md): ROCK-IT's `RockitGasDosing:0`: the gas dosing hardware, a system of
systems: the mass flow controllers (`mfc_1` … `mfc_10`), two back pressure
controllers, the valve terminal (`valves`, a `RockitValveManifold`) and the
reference flow meter (`flow_calibrator`). Every part is required but
`mfc_10`, the MFC of the FTIR dilution, which a setup may be without: its
row is left out then.

  - [HZB.Systems.RockitGasRouting](HZB.Systems.RockitGasRouting.md): ROCK-IT's `RockitGasRouting:0`: nodebook's `GasRouting` with the domains
of the ROCK-IT piping fixed. The modes of each domain follow the module's
datainfo.

  - [HZB.Systems.RockitHardware](HZB.Systems.RockitHardware.md): ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
node declares them over its proxies: the gas dosing, the reactor cell, the
gas analysis and, where the setup has one, the sample changer
(`sample_changer`).
  - [HZB.Systems.RockitHardware.Piping](HZB.Systems.RockitHardware.Piping.md): The piping of the ROCK-IT setup as a graph, for the synoptic
(`HZB.Systems.RockitHardware.Synoptic`): which pipe sections are open to
gas for the current valve and switch readings.
  - [HZB.Systems.RockitHardware.Synoptic](HZB.Systems.RockitHardware.Synoptic.md): The piping of the ROCK-IT setup as one drawing, after the user interface
mockup ("User Interface_V2"): the ten gas lines with their valves and
MFCs, the switches, the reactor cell, the back pressure controllers, the
flow calibrator and the analyzers, in the mockup's coordinates
(2000 × 870).
  - [HZB.Systems.RockitValveManifold](HZB.Systems.RockitValveManifold.md): ROCK-IT's `RockitValveManifold:0`: nodebook's `ValveManifold` with the
valves of the ROCK-IT piping fixed: `V0_1` … `V10_2` and the switches
`Switch1` … `Switch6`, each `closed` or `open`.

- SOTEX systems
  - [HZB.Systems.BatteryHotel](HZB.Systems.BatteryHotel.md): SOTEX's `BatteryHotel:0`: the battery hotel, a system of its six slots
(`slot1` … `slot6`, each a `BatteryHotelSlot`).
  - [HZB.Systems.BatteryHotel.Overview](HZB.Systems.BatteryHotel.Overview.md): The slots of the battery hotel side by side: a card per slot with what its
queue does and the cell's potential, current, pressure and temperature
(`HZB.Systems.BatteryHotelSlot.summary/1`). Nothing is operated here: a
card is a link to the view of its slot, live from a live view and in the
same recording, at the same time, from a historical one. The card of a slot
without a view is no link.
  - [HZB.Systems.BatteryHotelSlot](HZB.Systems.BatteryHotelSlot.md): SOTEX's `BatteryHotelSlot:0`: one slot of the battery hotel, a system of
systems: the potentiostat channel of the cell in it (`potentiostat`), and
the control of the pressure on the cell and of its temperature, each with
a controller (`pressure_control`, `temperature_control`) and a separate
sensor at the cell (`pressure`, `temperature`).
  - [HZB.Systems.BatteryHotelSlot.Synoptic](HZB.Systems.BatteryHotelSlot.Synoptic.md): The drawing of one slot of the SOTEX battery hotel: the cell between the
press above it and the heater under it, and beside each of the three a
box for what acts there. It is narrow, for one column of a view.

- Building blocks
  - [HZB.Systems.Compounds](HZB.Systems.Compounds.md): A table of compounds and their concentrations: `value` is an array of
numbers, a second array parameter names its elements. Used by
`GasChromatograph` (`_peak_list`) and `FTIRGasAnalyzer` (`_gas_type`).
  - [HZB.Systems.Regulated](HZB.Systems.Regulated.md): The panel of a regulated quantity (a `Drivable`, mostly nodebook's
`_Calibratable`): its value, target, setpoint, ramp and tolerance, the
calibration readings, `stop`, and its plot. `MassFlowController`,
`PressureController` and `TemperatureController` build on it.

  - [HZB.Systems.Sensor](HZB.Systems.Sensor.md): The panel of a plain reading (a `Readable`): value, status and plot.
`PressureSensor` and `TemperatureSensor` build on it.

  - [HZB.Systems.View](HZB.Systems.View.md): Shared building blocks of the definitions in this repository.

- Roles
  - [HZB.Systems.FTIRGasAnalyzer.Concentration](HZB.Systems.FTIRGasAnalyzer.Concentration.md): The `concentration` role of `HZB.Systems.FTIRGasAnalyzer`: concentrations labelled by compound.
  - [HZB.Systems.GasChromatograph.Concentration](HZB.Systems.GasChromatograph.Concentration.md): The `concentration` role of `HZB.Systems.GasChromatograph`: concentrations labelled by compound.
  - [HZB.Systems.GasMixture.Composition](HZB.Systems.GasMixture.Composition.md): The `composition` role of `HZB.Systems.GasMixture`: a plot of two panels,
the fraction of each gas (labelled from `gas_list`) as stacked areas, so
the mixture shows at a glance, and below it the total flow with its
target.

  - [HZB.Systems.MassFlowController.Flow](HZB.Systems.MassFlowController.Flow.md): The `flow` role of `HZB.Systems.MassFlowController`, for the dashboard: a
card with the selected gas as its coloured badge beside the status, the flow, the target and
the setpoint the controller regulates to now, and a module plot of flow, target and
setpoint, with the control valve's opening on a second axis (hidden at
first).

  - [HZB.Systems.MassSpectrometer.Spectrum](HZB.Systems.MassSpectrometer.Spectrum.md): The `spectrum` role of `HZB.Systems.MassSpectrometer`, for the dashboard:
a card with the vacuum pressure, the scan cycle and mode as readback, the
latest spectrum as a small chart, and go/stop; and the spectrum plotted
against `_mass`.

  - [HZB.Systems.PotentiostatChannel.CellPlots](HZB.Systems.PotentiostatChannel.CellPlots.md): The cell's potential and current over time, from one of two sources: the
monitors (`potential_monitor`, `current_monitor`), which read while the
queue is idle but, on some potentiostats, not all the time while a
technique runs, or the recorded channels (`potential`, `current`), which
have data only while one runs.
  - [HZB.Systems.PotentiostatChannel.Controls](HZB.Systems.PotentiostatChannel.Controls.md): Starting, pausing and stopping the queue of a potentiostat channel: the
queue's `go`, `hold` and `stop` as buttons that say what they do, with a
line beside them saying what the queue waits for.
  - [HZB.Systems.PotentiostatChannel.Cycle](HZB.Systems.PotentiostatChannel.Cycle.md): Which cycle of the running item runs, as "cycle x / n": x from the `cycle`
channel (0-based, shown from 1, at most n), n from the item's `cycles`
parameter or, when the item leaves it out, its technique's default in
`_item_schema`. A sample of an earlier run (the `sequence` channel behind
the queue's `_current_sequence`) counts as the first cycle. Nothing for a
technique without cycles or without the `cycle` channel.
  - [HZB.Systems.PotentiostatChannel.ItemSchema](HZB.Systems.PotentiostatChannel.ItemSchema.md): Reads the JSON Schema of a queue item that nodebook's potentiostat queue
publishes in `_item_schema`, as far as the technique form needs it: the
techniques, and for each the fields of its parameters.
  - [HZB.Systems.PotentiostatChannel.QueueEditor](HZB.Systems.PotentiostatChannel.QueueEditor.md): The queue of a potentiostat channel: the items of `_queue` as a list that
can be reordered, edited and pruned, the finished runs of `_history`, one
of which can be queued again, and a form for a new item generated from
`_item_schema` (`HZB.Systems.PotentiostatChannel.ItemSchema`).

- Testing
  - [SecantSystems.ViewCase](SecantSystems.ViewCase.md): Tests for system views: match a view against sample modules the way the
service does, and render its body, live or historical, without a node or a
database.

