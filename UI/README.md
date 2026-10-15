# VAPOR

**Volumetric Analysis & Pressurant Output Report** is a programmatic MATLAB
interface to the repository's sizing, pressurant, and flight calculations.
Run it independently of `LiquidFlightVehicle.m`.

## Launch

From the repository root in MATLAB:

```matlab
addpath('UI');
LiquidFlightVehicleUI;
```

MATLAB R2025b and Aerospace Toolbox are the verified environment. No App
Designer project, web server, or additional toolbox is required for the UI.
Opening `UI/LiquidFlightVehicleUI.m` in the editor and clicking Run also works.
The UI adds its own folder and the model folders to MATLAB's search path, so
its callbacks work even if the current folder changes during a run.

## Working with inputs

1. Select Scorpion or heritage Taipan. Defaults come from `Vehicles/`.
2. Expand input sections with **[+]**, or search by label/variable name.
3. Edit the Value column in the displayed units. Select a row for its purpose
   and underlying MATLAB variable. Boolean controls accept true/false or 1/0.
4. Click **Run / rerun model**. Status text identifies the calculation stage.

Design inputs come first: burn limits, tank pressures and temperatures, vehicle mass,
propellant loading, dimensions, wall choices and layout. Engine and cylinder
specifications follow. Material properties and model settings are separated
below them; physical constants are read-only. All editable defaults come from
the vehicle files, including values normally held fixed during a design study.

For Scorpion mass studies, use **Vehicle mass > Added vehicle mass [kg]**.
This is an increment above the existing miscellaneous/plumbing allowance,
counted once and carried through burnout. It affects TWR and flight, and may
shorten the automatically selected burn if the TWR limit becomes binding.
At a fixed burn duration, it does not change tank dimensions or thermal results.

Under **Nitrogen bottle**, **Empty assembly mass** already includes the valve.
**Estimated valve mass** is subtracted from that total to obtain the wall mass
used for heat transfer. Changing valve mass alone does not add vehicle weight;
it changes the split of an existing total. It must be less than the assembly
mass. Use the separate vehicle-mass input for payload or hardware increments.

With automatic burn sizing enabled, **Burn duration** shows **Run to solve**
until a successful calculation, then shows the solved number in seconds.
Changing an input clears that displayed solution until the next run. Turn off
**Solve longest feasible burn** to enter a manual duration.

Edits stay in the app session. **Save case** stores editable values in a MAT
file. **Load case** restores them; rerun to calculate results. Switching vehicles
or resetting inputs reloads the vehicle defaults. Save a case before switching
if you want to keep edits.

Aerodynamic tables are read-only under **Data & log**. Runs load them from the
vehicle's data source; older cases containing aerodynamic tables skip those
tables and show a notice. The current source is the four-inch dataset and still
needs replacement with eight-inch data. The UI does not scale or invent a new
drag curve. Flight currently uses the zero-degree table.

Derived inputs, such as Scorpion thrust, tank inner diameter, and cylinder wall
mass, follow their source inputs automatically. Engine changes still require
consistent CEA data. Automatic burn sizing requires the fixed cylinder and
coupled thermal/blowdown models. Invalid cases produce an error in the status
and log; they do not replace the last successful result.

Editing inputs marks existing results as out of date and disables result
export until a successful rerun. Runs are synchronous; controls are disabled
while calculating. No Parallel Computing Toolbox or background process is used.

## Result pages

| Page | Contents |
| --- | --- |
| Overview | Burn, mass, length, TWR, delta-V, apogee, propellant quantities, mass breakdown, and constraint checks; metric and imperial values |
| Tanks | Click a tank or choose its name to see its dimensions, capacity, mass, and pressure in both unit systems beside 2D/3D envelopes |
| View | Check the pressure, temperature, inventory, flow, flight, or mass-breakdown graphs to display; selecting graphs does not rerun the model |
| Systems | Tank gaps and future vehicle dimensions, plus empty panels for center of gravity, center of pressure, stability, feed system, recovery, and structural loads |
| Data & log | All sizing outputs, resolved engine inputs, burn result, flight outputs/histories, thermal and flow histories, constants, aerodynamic tables, and run messages |

All 54 sizing outputs and the original eight flight outputs are retained in
the result. History arrays are displayed as dedicated tables; the complete
original arrays remain in the MAT export. Scorpion also exposes thrust, signed
drag, Mach, dynamic pressure, and mass histories from the flight integrator.
Extra heritage histories are marked unavailable rather than reconstructed with
different equations. Its original numerical outputs remain intact.

Nitrogen flow is derived from the change in gas inventory over each thermal
integration interval. It is plotted at interval midpoints, with SCFM based on
the input standard temperature and pressure. It is not a regulator sizing model.

The tank drawings show modeled outer envelopes, not fabrication geometry.
The cylinder envelope includes its valve length. Engine/bay/nose dimensions
are not included in the sizing length or tank plot. The Systems panels are
placeholders and do not imply calculated values for unmodeled systems.

## Export

**Export results** exports the displayed successful run without recalculating:

- **XLSX:** sizing, input and constant tables, constraints, flight/thermal/flow
  histories, engine/burn information, and aerodynamic tables.
- **MAT:** the complete `result` struct, including original numerical arrays.
- **PNG:** an image of the selected app page, including visible inputs/status.

You choose the destination. Running the UI does not call `writeResults` or
overwrite the script's existing `Outputs/` files. Script-only output controls
(`writedata`, `writefilename`) and the fixed stack order are not UI edit fields.

## Code layout

Only three MATLAB files implement the interface:

- `LiquidFlightVehicleUI.m`: window layout, nested callbacks, display tables,
  plots, and save/load/export actions.
- `uiInputDefinitions.m`: editable field names, groups, labels, unit conversions,
  bounds, explanations, and case validation. Defaults come from the vehicle files.
- `runUIModel.m`: calls to the shared model and named result
  structs. It does not open windows or write files.

The shared `getInputs` accepts an optional input override struct and refreshes
dependent geometry before deriving performance. `runFlightSimulation` offers
an optional ninth history output. Existing script calls use their original
arguments and outputs.

To add an input, define its default in the vehicle file and add a catalogue row
in `uiInputDefinitions`; its group controls the input section. New groups appear
at the bottom; put them in `buildInputSections` to choose another order. Keep physical equations in
the shared model. To add a
result, return it from the appropriate model function, name it in `runUIModel`,
then add a plot or table in `LiquidFlightVehicleUI` if useful. Scalar struct
fields automatically appear in the data browser.

For calculation-only use:

```matlab
addpath('UI');
R = runUIModel('Scorpion');
R.sizing.m_total_kg
R.inputs.t_burn_s
```

MATLAB UI reference: [Programmatic app development](https://www.mathworks.com/help/matlab/develop-apps-programmatically.html).
