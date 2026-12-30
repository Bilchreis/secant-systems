# Sim node descriptions

The descriptions (`describe` replies, pretty-printed) of the simulated SEC
nodes of the repositories whose systems `lib/` defines, with their `systems`
property. `SecantSystems.ViewCase.load_node/1` reads them, so the views are
tested against what the nodes declare, role paths resolved as the service
resolves them.

| Files | Repository | Commit |
|---|---|---|
| `nodebook_*.json` | <https://codebase.helmholtz.cloud/hzb/secop/nodebook> | `394518b` (2026-12-01) |
| `nodebook_abstraction_layer.json`, `nodebook_gas_operation.json` | the same | `1efc564` (2026-12-23, v0.0.41), read from their running sim nodes |
| `nodebook_potentiostat.json` (the simulated potentiostat, `sim_potentiostat_cfg.py`) | the same | `2e27051` (2026-12-08), read from its running sim node |
| `rockit_*.json` | <https://codebase.helmholtz.cloud/hzb/secop/se-deployments/rock-it> | `ee441f3` (2026-12-01) |
| `rockit_hardware_sample_changer.json` (with the sample changer) | the same | `6c48a9c` (2026-12-07), read from its running sim node |
| `rockit_abstraction_layer.json` (without the MFC of the FTIR dilution, `ROCKIT_SIM_FTIR_DILUTION=0`, the gas analysis and the sample changer), `rockit_abstraction_layer_ftir_dilution.json` (with the MFC group of the FTIR dilution and the sample changer) | the same | `8de9572` (2026-12-23), read from their running sim nodes |
| `rockit_abstraction_layer_reactor.json` (with the MFC group of the FTIR dilution, the sample changer and the gas analysis; its calibration is a `RockitFlowCalibration`) | the same | `986df54` (2026-12-26), read from its running sim node |
| `sotex_hotel.json` (the simulated battery hotel, `sim_hotel_cfg.py`, with its six slots proxied from the potentiostat, pressure and temperature nodes) | <https://codebase.helmholtz.cloud/hzb/secop/se-deployments/sotex-potentiostats> | `eca5bec` (2026-12-14), read from its running sim node |

Each was captured by starting the sim node the way that repository's
`test/test_secop_systems.py` does (with the device nodes it needs) and
reading its description with frappy's `SecopClient`. To refresh them, run
those repositories' sim nodes again and replace the files; the tests then
show which views no longer match.
