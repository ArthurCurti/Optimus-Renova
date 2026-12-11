
clc;
clear;
close all;

%% 1. Select OpenFAST results folder
folderPath = uigetdir(pwd, 'Select OpenFAST OUT files');

if folderPath == 0
    return;
end

files = dir(fullfile(folderPath, '*.out'));

if isempty(files)
    error('No .out files found!');
end

%% 2. Settings
ignoreInitialTime = 100;  % Ignore transient period (s)
minWindSpeed = 0.5;        % Minimum valid wind speed (m/s)
velocityStep = 0.5;        % Wind speed grouping interval

% Store simulation results
SimulationResults = [];

%% 3. Read each OUT file
for k = 1:length(files)

    filePath = fullfile(folderPath, files(k).name);

    fprintf('Processing: %s\n', files(k).name);

    fid = fopen(filePath, 'r');

    if fid == -1
        warning('Cannot open %s', files(k).name);
        continue;
    end

    % Read OpenFAST header
    header = cell(8,1);

    for j = 1:8
        header{j} = fgetl(fid);
    end

    fclose(fid);

    % Find channel names
    channelNames = strsplit(strtrim(header{7}));

    velocityIndex = find(strcmp(channelNames,'Wind1VelX'),1);
    powerIndex = find(strcmp(channelNames,'GenPwr'),1);

    if isempty(velocityIndex) || isempty(powerIndex)
        warning('Required channels missing in %s',files(k).name);
        continue;
    end

    %% Read numerical data
    data = readmatrix(filePath, ...
        'FileType','text', ...
        'NumHeaderLines',8);

    if isempty(data) || size(data,2) < max(velocityIndex,powerIndex)
        warning('Invalid data in %s',files(k).name);
        continue;
    end

    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    %% Remove transient and invalid data
    valid = time >= ignoreInitialTime & ...
            isfinite(velocity) & ...
            isfinite(power) & ...
            velocity >= minWindSpeed;

    velocity = velocity(valid);
    power = power(valid);

    if isempty(velocity)
        warning('No valid data in %s',files(k).name);
        continue;
    end

    %% Calculate average for each simulation
    avgVelocity = mean(velocity);
    avgPower = mean(power);

    SimulationResults = [SimulationResults;
        avgVelocity, avgPower];

end

%% 4. Check results
if isempty(SimulationResults)
    error('No valid simulation results found.');
end

%% 5. Group simulations by wind speed
windBins = round(SimulationResults(:,1)/velocityStep)*velocityStep;

uniqueWind = unique(windBins);

AverageWind = zeros(length(uniqueWind),1);
AveragePower = zeros(length(uniqueWind),1);
StdPower = zeros(length(uniqueWind),1);

for k = 1:length(uniqueWind)

    idx = windBins == uniqueWind(k);

    AverageWind(k) = mean(SimulationResults(idx,1));
    AveragePower(k) = mean(SimulationResults(idx,2));
    StdPower(k) = std(SimulationResults(idx,2));

end

%% 6. Remove zero and invalid points
valid = AverageWind >= minWindSpeed & ...
        isfinite(AveragePower);

AverageWind = AverageWind(valid);
AveragePower = AveragePower(valid);
StdPower = StdPower(valid);

%% 7. Plot Power Curve
figure('Color','w');

scatter(AverageWind,AveragePower,55,'filled');
hold on;

plot(AverageWind,AveragePower,'-','LineWidth',2);

grid on;
xlabel('Wind Velocity (m/s)');
ylabel('Average Generator Power (kW)');

title('OPTIMUS 8 MW - Average Power Curve');

legend('Simulation Points','Average Power Curve', ...
    'Location','best');

set(gca,'FontSize',12);

%% 8. Export Excel
Results = table(AverageWind,AveragePower,StdPower, ...
    'VariableNames', ...
    {'WindVelocity_ms','AverageGenPwr_kW','StdGenPwr_kW'});

SimulationTable = array2table(SimulationResults, ...
    'VariableNames', ...
    {'Simulation_AverageWind_ms','Simulation_AveragePower_kW'});

excelFile = fullfile(folderPath,'OPTIMUS_Average_Power_Curve.xlsx');

writetable(Results,excelFile,'Sheet','Average Power Curve');

writetable(SimulationTable,excelFile,'Sheet','Individual Simulations');

%% 9. Add Excel Scatter Chart
% Create chart using Excel ActiveX (Windows only)
try
    Excel = actxserver('Excel.Application');
    Excel.Visible = false;

    Workbook = Excel.Workbooks.Open(excelFile);
    Sheet = Workbook.Sheets.Item('Average Power Curve');

    lastRow = height(Results)+1;

    ChartObj = Sheet.ChartObjects.Add(350,20,600,350);
    Chart = ChartObj.Chart;

    Chart.ChartType = 74; % XY Scatter with smooth lines and markers

    Series = Chart.SeriesCollection.NewSeries;
    Series.XValues = Sheet.Range(['A2:A',num2str(lastRow)]);
    Series.Values = Sheet.Range(['B2:B',num2str(lastRow)]);
    Series.Name = 'Average Generator Power';

    Chart.HasTitle = true;
    Chart.ChartTitle.Text = 'OPTIMUS 8 MW Power Curve';

    Chart.Axes(1).HasTitle = true;
    Chart.Axes(1).AxisTitle.Text = 'Wind Velocity (m/s)';

    Chart.Axes(2).HasTitle = true;
    Chart.Axes(2).AxisTitle.Text = 'Generator Power (kW)';

    Workbook.Save;
    Workbook.Close;
    Excel.Quit;
    delete(Excel);

catch ME
    warning('Excel chart creation failed: %s',ME.message);
end

fprintf('\nExcel export completed successfully!\n');
fprintf('File saved: %s\n',excelFile);
