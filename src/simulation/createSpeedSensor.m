function sensor = createSpeedSensor(settings, duration)
%CREATESPEEDSENSOR Rotor speed sensor, ready for a simulation.
%   SENSOR = CREATESPEEDSENSOR() is ideal: it reports the exact rotor speed.
%   SENSOR = CREATESPEEDSENSOR(SETTINGS, DURATION) adds the noise, the bias and
%   the filter that SETTINGS describes, in the format of
%   disturbanceConfig().sensor. DURATION is the length of the simulation (s).
%
%   SENSOR works like a controller. Its fields are
%     initialState - Everything the sensor remembers, before the first
%                    measurement. Starting from it again resets the sensor.
%     update       - Function that performs one measurement:
%                      state = sensor.update(state, rotorSpeed, time)
%   updateSpeedSensor describes the values in STATE.
%
%   All random errors are drawn here, before the simulation starts. They depend
%   only on the seed and the time. What the rotor or the controller does cannot
%   change them, so different controllers receive the same errors.

arguments
    settings (1,1) struct = idealSettings()
    duration (1,1) double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
end

validateSensorConfiguration(settings);

noise = 0;
sampleTime = Inf;
if settings.noise.isEnabled
    % Normal (Gaussian) distribution: small errors are common, large ones rare.
    sampleTime = settings.noise.sampleTime;
    sampleCount = floor(duration / sampleTime + 1e-6) + 1;
    noise = settings.noise.standardDeviation * ...
        randn(createRandomStream("noise", settings.noise.seed), sampleCount, 1);
end

sensor.initialState = struct("time", NaN, "noise", NaN, "bias", NaN, ...
    "measuredRotorSpeed", NaN, "filteredRotorSpeed", NaN, ...
    "isFilterActive", settings.filter.isEnabled);
sensor.update = @(state, rotorSpeed, time) ...
    updateSpeedSensor(settings, state, rotorSpeed, time, findNoise(noise, sampleTime, time));
end

function settings = idealSettings()
%IDEALSETTINGS No noise, no bias and no filter.
%   They are written here and not read from disturbanceConfig, because repeating a
%   stored simulation must not depend on the current project settings.
settings = struct("noise", struct("isEnabled", false), ...
    "bias", struct("value", 0, "startTime", 0, "endTime", Inf), ...
    "filter", struct("isEnabled", false));
end

function value = findNoise(noise, sampleTime, time)
%FINDNOISE Error at one moment. It stays the same for one sample time.
%   The tolerance keeps a rounding error from selecting the previous value.
value = noise(min(floor(time / sampleTime + 1e-6) + 1, numel(noise)));
end
