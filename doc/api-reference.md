# SECant systems v0.1.0 - API Reference

## Modules

- nodebook systems
  - [HZB.Systems.FTIRGasAnalyzer](HZB.Systems.FTIRGasAnalyzer.md): nodebook's `FTIRGasAnalyzer:0`: the concentrations quantified by an FTIR
(`concentration`) and, optionally, its raw spectrum (`spectrum`).
  - [HZB.Systems.FlowCalibration](HZB.Systems.FlowCalibration.md): nodebook's `FlowCalibration:0`: an automated calibration of flow
controllers against a reference flow meter (`calibration`). `go` runs it
with `_calibration_setting`, `value` holds the result.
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
  - [HZB.Systems.MassSpectrometer](HZB.Systems.MassSpectrometer.md): nodebook's `MassSpectrometer:0`: a mass spectrometer whose acquisition
(`spectrum`) records a spectrum against `_mass` on `go`.
  - [HZB.Systems.PotentiostatChannel](HZB.Systems.PotentiostatChannel.md): nodebook's `PotentiostatChannel:0`: one channel of a potentiostat. A
queue of techniques (`queue`, an `AcquisitionController`) records the
channels `t`, `potential`, `current`, `cycle`, `sequence` and optionally
`frequency`; two monitors show the present potential and current.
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
`RockitGasRouting`), and for each of the three MFC groups its gas mixture
(`mfc_group_<n>`) and its automated flow calibration
(`mfc_group_<n>_calibration`).

  - [HZB.Systems.RockitGasAnalysis](HZB.Systems.RockitGasAnalysis.md): ROCK-IT's `RockitGasAnalysis:0`: the gas analyzers, a system of systems:
a mass spectrometer, a micro gas chromatograph and an FTIR. Every part is
required.

  - [HZB.Systems.RockitGasDosing](HZB.Systems.RockitGasDosing.md): ROCK-IT's `RockitGasDosing:0`: the gas dosing hardware, a system of
systems: ten mass flow controllers (`mfc_1` … `mfc_10`), two back pressure
controllers, the valve terminal (`valves`, a `RockitValveManifold`) and the
reference flow meter (`flow_calibrator`). Every part is required.

  - [HZB.Systems.RockitGasRouting](HZB.Systems.RockitGasRouting.md): ROCK-IT's `RockitGasRouting:0`: nodebook's `GasRouting` with the domains
of the ROCK-IT piping fixed. The modes of each domain follow the module's
datainfo.

  - [HZB.Systems.RockitHardware](HZB.Systems.RockitHardware.md): ROCK-IT's `RockitHardware:0`: all devices of the setup, as the hardware
node declares them over its proxies: the gas dosing, the reactor cell and
the gas analysis.
  - [HZB.Systems.RockitHardware.Piping](HZB.Systems.RockitHardware.Piping.md): The piping of the ROCK-IT setup as a graph, for the synoptic
(`HZB.Systems.RockitHardware.Synoptic`): which pipe sections carry flow for
the current valve, switch and MFC readings.
  - [HZB.Systems.RockitHardware.Synoptic](HZB.Systems.RockitHardware.Synoptic.md): The piping of the ROCK-IT setup as one drawing, after the user interface
mockup ("User Interface_V2"): the ten gas lines with their valves and
MFCs, the switches, the reactor cell, the back pressure controllers, the
flow calibrator and the analyzers, in the mockup's coordinates
(2000 × 870).
  - [HZB.Systems.RockitValveManifold](HZB.Systems.RockitValveManifold.md): ROCK-IT's `RockitValveManifold:0`: nodebook's `ValveManifold` with the
valves of the ROCK-IT piping fixed: `V0_1` … `V10_2` and the switches
`Switch1` … `Switch6`, each `closed` or `open`.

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
  - [HZB.Systems.GasMixture.Composition](HZB.Systems.GasMixture.Composition.md): The `composition` role of `HZB.Systems.GasMixture`: the fraction of each
gas (labelled from `gas_list`) and, on the second axis, the total flow.

  - [HZB.Systems.MassSpectrometer.Spectrum](HZB.Systems.MassSpectrometer.Spectrum.md): The `spectrum` role of `HZB.Systems.MassSpectrometer`: the spectrum plotted against `_mass`.

- Testing
  - [SecantSystems.ViewCase](SecantSystems.ViewCase.md): Tests for system views: match a view against sample modules the way the
service does, and render its body, live or historical, without a node or a
database.

