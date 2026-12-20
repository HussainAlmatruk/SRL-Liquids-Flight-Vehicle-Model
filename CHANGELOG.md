# VAPOR changelog

## Version 4 · December 19, 2026

VAPOR now reports a separate burn limit for liftoff thrust-to-weight ratio, stack length and pressurization. Scorpion is the default case. Sandbox uses the same vehicle with simplified physics for hand checks.

### Updating from v3

1. **Keep any results you need.** Copy edited workbooks and plots out of `Outputs/` before updating. Version 4 removes the old Scorpion workbook and plots from the repository. Running the script writes fresh files there.
2. **Start from the repository folder.** Run `LiquidFlightVehicleUI` or `LiquidFlightVehicle`. Remove old `V3_Files` paths from custom startup scripts. The launchers add the folders they use.
3. **Recreate v3 cases.** The input names, units and pressure model changed. A v3 MAT file can contain fields v4 rejects. Transfer the assumptions you need into a fresh Scorpion case, check the pre-press source and save a new case. Earlier v4 cases without a component inventory open with an empty inventory.
4. **For Taipan work**, use the [last v3 checkout](https://github.com/HussainAlmatruk/SRL-Liquids-Flight-Vehicle-Model/tree/8302f710efbea3f3fd6ce06ec199e2df554f6f80). [Archive/Taipan](Archive/Taipan/) keeps the input file, optimization script and example outputs. The v4 launcher offers Scorpion and Sandbox.

### Changes to the model

| Area | What changed |
| --- | --- |
| Burn search | Replaced the fixed time grid with bisection. The solver checks liftoff thrust-to-weight ratio, counted stack length and pressurization separately, resizing tanks for each trial. It reports each limit, the selected burn and the search cap. |
| Feed pressures | The LOX and Jet-A branches have separate required pressures based on the engine and feed losses. The shared maximum expected operating pressure (MEOP) is a separate input. |
| Nitrogen supply | Scorpion uses a real-gas property table generated with CoolProp. The model follows the bottle, AE 873-D regulator, check valves and gas above both liquids. It accounts for regulator droop, bottle depletion and the selected pre-press source. Ideal gas and regulator options remain available. |
| Heat and mass transfer | The calculation tracks heat exchange with the liquids, exposed tank walls and bottle wall, plus estimated nitrogen uptake by LOX. It reports energy and mass balances. |
| Tanks and vehicle | The model includes domed tanks, wall thickness inputs, empty tank mass overrides and a revised hardware allowance. The stack now includes the engine, bays, gaps and nose cone. The list in `stack_sections_in_limit` controls which sections count toward the length limit. |
| Flight | A built-in atmosphere model removes the Aerospace Toolbox dependency. The vertical simulation reports tower exit, apogee, Mach and dynamic pressure. Drag data remains provisional. |

### Changes to the interface and files

- **Overview** separates wet, dry and burnout mass. Checks cover liftoff thrust-to-weight ratio, stack length, regulator lock-up against MEOP and the design pressurization run. An edit marks the checks pending until a new run succeeds.
- **Inputs** use switches and dropdowns for model settings. Pressure fields distinguish absolute pressures from drops and margins. Invalid numeric text keeps the previous value. Enter `NaN` to clear a tank mass override.
- **Plots** start visible. Each tab remembers its selections for the session. You can drag pane dividers, open plots in separate windows and select tanks in the vehicle drawing.
- **Mass** stores component names, locations, masses, center-of-gravity stations and notes with the case. The simulation still uses the vehicle mass inputs.
- **Sensitivity** puts the completed design inputs above two optional comparison charts. The workbook labels the design and comparison durations separately. The script retains an optional What-if run beyond modeled limits. The UI skips it.
- **Outputs** include a feed pressure budget, burn limits, stack, mass, time histories and placeholder inputs. The script and UI share the plot and workbook code in `output/`.
- **Code and tests** move the calculations into `model/`, with `runCase` as the shared entry point. Regulator data lives in `Regulators/`. The [test suites](tests/) replace `runModelChecks` and keep a copy of the v3 thermal calculation for comparison under matching assumptions.

See the [README](README.md) for launch commands, expected Scorpion results and the test commands.
