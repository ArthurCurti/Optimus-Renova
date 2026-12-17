
clc;
clear;
close all;

%% =========================================================
%  EOG WIND FILE GENERATOR
%  Change mean wind speed + Gust amplitude + Gust starting time
%  Original file: EOG_12.wnd
%% =========================================================

%% 1. USER SETTINGS

inputFile = 'EOG_12.wnd';

% Select desired mean wind speed
WindSpeed = 12;       % Change to 10, 12, etc.

% Gust timing
OldGustStart = 30;   % Original gust starting time
NewGustStart = 100;  % New gust starting time

% IEC parameters (verify against your turbine/site definition)
D = 170;             % Rotor diameter [m]
Iref = 0.16;         % Turbulence reference intensity
Vref = 42.5;         % Wind class II [m/s]
Lambda1 = 42;        % Assumes hub height >= 60 m

% Retain the previous calculation assumption
GustPeakFactor = 0.74;

%% 2. OUTPUT FILE NAME

outputFile = sprintf('EOG_%gms_Gust_%gs.wnd', ...
    WindSpeed, NewGustStart);

%% 3. IEC GUST CALCULATION

Ve1 = 0.8 * Vref;

sigma1 = Iref * (0.75 * WindSpeed + 5.6);

Vgust = min( ...
    1.35 * (Ve1 - WindSpeed), ...
    3.3 * sigma1 / (1 + 0.1 * D / Lambda1));

TargetGustPeak = GustPeakFactor * Vgust;

%% 4. READ ORIGINAL WIND FILE

lines = readlines(inputFile);

data = [];

for i = 1:numel(lines)

    line = strtrim(lines(i));

    if line == "" || startsWith(line,"!")
        continue;
    end

    values = regexp(line,'\s+','split');

    row = str2double(values);

    if numel(row) == 8 && all(isfinite(row))
        data = [data; row]; %#ok<AGROW>
    end

end

if isempty(data)
    error('No valid 8-column wind data found.');
end

%% 5. CHECK ORIGINAL GUST

OriginalGustPeak = max(data(:,8));

if OriginalGustPeak <= 0
    error('Invalid original positive Gust Speed peak.');
end

ScaleFactor = TargetGustPeak / OriginalGustPeak;

%% 6. SHIFT GUST STARTING TIME

OriginalTime = data(:,1);

NewTime = OriginalTime;

% Shift all samples from the original gust start onwards
NewTime(OriginalTime >= OldGustStart) = ...
    OriginalTime(OriginalTime >= OldGustStart) ...
    + (NewGustStart - OldGustStart);

%% 7. CREATE CONTINUOUS TIME SERIES

% Determine original time resolution
dt = min(diff(OriginalTime(OriginalTime >= OldGustStart)));

if isempty(dt) || dt <= 0
    error('Cannot determine wind file time resolution.');
end

% New continuous time vector
Time = (0:dt:max(NewTime))';

%% 8. REBUILD WIND DATA

NewData = zeros(length(Time),8);

% Time column
NewData(:,1) = Time;

% Mean wind speed
NewData(:,2) = WindSpeed;

% Keep original direction
NewData(:,3) = data(1,3);

% Vertical wind speed
NewData(:,4) = data(1,4);

% Horizontal shear
NewData(:,5) = data(1,5);

% Power law exponent
NewData(:,6) = data(1,6);

% Linear vertical shear
NewData(:,7) = data(1,7);

% Shift and interpolate Gust Speed
Gust = interp1( ...
    NewTime, data(:,8), Time, 'linear', 0);

% Scale Gust amplitude
NewData(:,8) = Gust * ScaleFactor;

%% 9. SAVE NEW WIND FILE

fid = fopen(outputFile,'w');

if fid == -1
    error('Cannot create output file.');
end

% Original header
for i = 1:3
    fprintf(fid,'%s\n',lines(i));
end

% Write numerical data
for i = 1:size(NewData,1)

    fprintf(fid, ...
        '%.2f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\n', ...
        NewData(i,:));

end

fclose(fid);

%% 10. DISPLAY RESULTS

fprintf('\n====================================\n');
fprintf('       EOG FILE GENERATED\n');
fprintf('====================================\n');

fprintf('Wind Speed       = %.2f m/s\n',WindSpeed);
fprintf('Original Gust    = %.2f s\n',OldGustStart);
fprintf('New Gust Start   = %.2f s\n',NewGustStart);
fprintf('Gust Amplitude   = %.3f m/s\n',Vgust);
fprintf('Target Peak      = %.3f m/s\n',TargetGustPeak);
fprintf('Scale Factor     = %.4f\n',ScaleFactor);
fprintf('Time Step        = %.3f s\n',dt);
fprintf('Simulation End   = %.2f s\n',Time(end));
fprintf('Output File      = %s\n',outputFile);

%% 11. PLOT WIND SPEED

figure;

plot(Time,NewData(:,2),'b','LineWidth',1.5);
hold on;

plot(Time,NewData(:,2)+NewData(:,8), ...
    'r','LineWidth',1.5);

xline(NewGustStart,'--k','Gust Start');

xlabel('Time [s]');
ylabel('Wind Speed [m/s]');

legend('Mean Wind Speed','Mean + Gust','Location','best');

title('EOG Wind Profile');

grid on;

xlim([NewGustStart-20, NewGustStart+25]);

%% 12. PLOT GUST COMPONENT

figure;

plot(Time,NewData(:,8),'LineWidth',1.5);

xlabel('Time [s]');
ylabel('Gust Speed [m/s]');

title('EOG Gust Component');

grid on;

xlim([NewGustStart-5, NewGustStart+15]);
