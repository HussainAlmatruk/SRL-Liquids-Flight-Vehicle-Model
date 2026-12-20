# VAPOR v4

**CU Sounding Rocket Lab · Liquids Flight Vehicle Model**

Hussain Almatruk and Jonathan Forte

VAPOR estimates the longest burn the Scorpion engine can sustain on Rattler within the modeled vehicle limits. It sizes the LOX and Jet-A tanks, tracks nitrogen use and tank pressures, and checks liftoff thrust-to-weight ratio and stack length. It also estimates vehicle mass and vertical flight performance.

[What changed since v3](CHANGELOG.md) · [Scorpion inputs](Vehicles/Scorpion.m) · [Model calculations](model/runCase.m)

## Run your first case

In MATLAB, set the current folder to the one containing `LiquidFlightVehicleUI.m`. In the Command Window, run

```matlab
LiquidFlightVehicleUI
```

1. Choose **Scorpion** for the Rattler design or **Sandbox** for a simplified comparison with ideal-gas nitrogen and a perfect regulator.
2. Click **Run model**. In **Overview**, read the **Design burn** and the constraint that set it. Open **Checks** for warnings and assumptions that still need data.
3. Search for an input by label or variable name. Select its row to see what it controls. After an edit, the checks say **Pending** and the plots still show the last completed run. Click **Run model** again to refresh them.

VAPOR uses base MATLAB. The UI targets R2020b or newer. We tested v4 in R2025b. The repository includes the nitrogen property table, so you can run the model without Python or Aerospace Toolbox.

## Compare the UI and script

For a command-window report, figures and a workbook, run the script from the same folder. Save your work first. The script clears the workspace and closes figures.

```matlab
LiquidFlightVehicle
```

**Check the pre-press source before comparing results.** The two launchers use the same solver, but they start with different sources of nitrogen for pressurizing the tanks before ignition.

| Scorpion run | Pre-press source | Design burn with v4 defaults |
| --- | --- | ---: |
| New UI case or **Reset inputs** | Flight bottle | 9.85 s |
| Script using the vehicle file | Ground panel | 10.31 s |

To reproduce the script result in the UI, start a fresh Scorpion case, set **Pre-press gas from** to **ground** and click **Run model**. Check **Overview → Summary** to see which source a completed run used. A saved case restores its selected source.

## Read the results

- **Overview** shows liftoff, dry hardware and burnout masses separately. The counted stack excludes the nose cone in the Scorpion preset. The overall length includes it. A limit can come from the next longer trial even when the selected burn passes every check.
- **Pressurization** shows bottle and tank pressures, regulator droop, flow, temperatures and nitrogen use. The UI displays absolute pressures in psia and pressure differences in psi. Bottle pressure uses fill-site ambient as its reference. Tank and regulator pressures use launch-site ambient.
- **Vehicle** lets you select a tank in the drawing to inspect its dimensions and mass. **Flight** shows altitude, velocity, acceleration, dynamic pressure and Mach.
- **Mass** records component measurements and center-of-gravity stations from the engine exit toward the nose. Leave unknown measurements blank. The inventory stays separate from the simulation. Use **Vehicle mass → Added dry mass** to study extra hardware.
- **Sensitivity** shows the inputs from the completed design. **Run cap-sized study** sizes the tanks for the search cap and reports time to the first modeled limit or the cap. Compare those charts with their own baseline. The **Overview** burn comes from the full sizing search.
- **Data & log** contains the input values, time histories, placeholder list and run messages.

Use the checkboxes to hide plots and drag the dividers to resize panes. Open a chart from the **Plots** menu to keep it visible while you run another case. The separate window keeps the original data.

## Save or share a run

| What you need | How to get it |
| --- | --- |
| An editable case for a teammate | **Save case** writes the vehicle, inputs and Mass inventory to a MAT file. Use **Load case**, then **Run model**. Save before switching vehicles to keep your input edits. |
| Results from the current run | **Export results** writes a workbook, a MATLAB result file or a PNG of the window. Use **Save case** separately to keep the inventory. |
| A repeatable script run | Set `vehicle_name` and `overrides` in [LiquidFlightVehicle.m](LiquidFlightVehicle.m). The script replaces matching files in `Outputs/` when `P.writedata` is true. Git ignores generated results. |

**Updating from v3?** Keep a copy of any edited outputs before pulling. Recreate older cases using the [v4 migration notes](CHANGELOG.md#updating-from-v3).

## Model assumptions

Use these estimates for preliminary design comparisons. Passing the software checks does not establish flight readiness.

The model prescribes engine flow and uses fixed feed losses. It represents the gas above each liquid with one temperature and estimates heat transfer. The regulator model fits droop below the chart's 10% limit. The flight estimate uses four-inch drag data for the eight-inch vehicle and omits wind, tilt and recovery. Review **Data & log → Placeholder inputs** before quoting results.

## Work on the model

- Change shared defaults in [Scorpion.m](Vehicles/Scorpion.m). [Sandbox.m](Vehicles/Sandbox.m) starts from those values. Keep calculated quantities in [deriveInputs.m](model/deriveInputs.m).
- Follow the calculation in [runCase.m](model/runCase.m). [Regulators/](Regulators/) holds the regulator data. [output/](output/) contains the report, plots and workbook code.
- You can also run the script in GNU Octave. It writes a CSV file for each worksheet. The interactive UI requires MATLAB.
- To rebuild the supplied nitrogen table, use [make_nitrogen_table.py](tools/make_nitrogen_table.py) with Python, CoolProp, NumPy and SciPy.

Run the checks from the repository folder in MATLAB. The dashboard and input tests open UI windows.

```matlab
addpath('tests')
runModelTests
runViewTests
runDashboardTests
runInputEditTests
```
