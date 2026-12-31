function config = turbineConfig()
%TURBINECONFIG Source values for the reduced-order turbine model.
%   CONFIG = TURBINECONFIG() returns the values that describe the NREL 5-MW
%   reference turbine, in the units that the sources use. Call
%   getTurbineParameters to check them and convert them to SI units.
%
%   Fields:
%     reference    - Values copied from the NREL report.
%     assumed      - Modelling choices that the report does not prescribe.
%     aerodynamics - Source and interpolation of the power coefficient table.
%     solver       - Numerical settings, which describe no physical property.
%
%   Derived values, such as swept area and total inertia, are not stored here.
%   getTurbineParameters calculates them, so they always match these inputs.
%
%   Page numbers refer to the printed pages of: J. Jonkman, S. Butterfield,
%   W. Musial and G. Scott, "Definition of a 5-MW Reference Wind Turbine for
%   Offshore System Development", NREL/TP-500-38060, 2009. The full table with
%   descriptions is in docs/engineering/turbine_parameters.md.

% --- Rated operating point ---
reference.ratedElectricalPower = 5.0e6;        % W, Table 1-1, p. 2
reference.ratedMechanicalPower = 5.296610e6;   % W, Table 7-2, p. 27
reference.ratedRotorSpeedRpm = 12.1;           % rpm, low-speed shaft, Table 1-1, p. 2
reference.ratedGeneratorSpeedRpm = 1173.7;     % rpm, high-speed shaft, Table 5-1, p. 14
reference.ratedGeneratorTorque = 43093.55;     % N*m, high-speed shaft, Table 7-2, p. 27

% --- Operating range ---
reference.cutInWindSpeed = 3.0;                % m/s, Table 1-1, p. 2
reference.ratedWindSpeed = 11.4;               % m/s, Table 1-1, p. 2
reference.cutOutWindSpeed = 25.0;              % m/s, Table 1-1, p. 2
reference.minPitchAngleDeg = 0.0;              % deg, Table 7-2, p. 27
reference.maxPitchAngleDeg = 90.0;             % deg, Table 7-2, p. 27

% --- Rotor geometry and air ---
reference.rotorRadius = 63.0;                  % m, half of 126 m, Table 1-1, p. 2
reference.preconeAngleDeg = 2.5;               % deg, Table 1-1, p. 2
reference.airDensity = 1.225;                  % kg/m^3, Appendix B input file, p. 44

% --- Inertia ---
reference.bladeCount = 3;                      % Table 1-1, p. 2
reference.hubRadius = 1.5;                     % m, half of 3 m, Table 1-1, p. 2
reference.bladeMass = 17740;                   % kg, Table 2-2, p. 6
reference.bladeFirstMoment = 363231;           % kg*m, about the blade root, Table 2-2, p. 6
reference.bladeSecondMoment = 11776047;        % kg*m^2, about the blade root, Table 2-2, p. 6
reference.hubInertia = 115926;                 % kg*m^2, low-speed shaft, Table 4-1, p. 13
reference.generatorInertia = 534.116;          % kg*m^2, high-speed shaft, Table 5-1, p. 14

% --- Drivetrain ---
reference.gearboxRatio = 97;                   % generator speed / rotor speed, Table 5-1, p. 14
reference.generatorEfficiency = 0.944;         % electrical / mechanical power, Table 5-1, p. 14

% --- Assumptions ---
% The report specifies a gearbox without friction losses (p. 14), so the
% model has no speed-dependent loss. Do not put the report's drive-shaft
% damping of 6,215,000 N*m/(rad/s) here: it damps the twisting of the shaft
% between rotor and generator, and does not slow the rotor down.
assumed.rotorDamping = 0;                      % N*m*s/rad, low-speed shaft

% --- Power coefficient table ---
projectRoot = string(fileparts(fileparts(mfilename('fullpath'))));
aerodynamics.tableFile = fullfile(projectRoot, "data", "raw", "nrel5mw", ...
    "Cp_Ct_Cq.NREL5MW.txt");
aerodynamics.interpolationMethod = "makima";   % smooth, without the overshoot of a spline

% --- Numerical settings ---
solver.relativeTolerance = 1e-6;
solver.absoluteTolerance = 1e-8;               % rad/s
solver.maxStep = 0.1;                          % s, so that short wind changes are not skipped
solver.outputTimeStep = 0.1;                   % s, spacing of the returned results

config.reference = reference;
config.assumed = assumed;
config.aerodynamics = aerodynamics;
config.solver = solver;
end
