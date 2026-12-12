
clc;
clear;
close all;

%% 1. Select OpenFAST results folder
folderPath = uigetdir(pwd,'Select OpenFAST OUT Files');

if folderPath == 0
    return;
end

files = dir(fullfile(folderPath,'*.out'));

if isempty(files)
    error('No .out files found!');
end

%% 2. Settings
ignoreInitialTime = 100;
minWindSpeed = 0.5;
velocityStep = 0.5;

AllVelocity = [];
AllPower = [];
AllTime = [];
FileNumber = [];
AllFileNames = strings(0,1);

SimulationResults = [];
SimulationNames = strings(0,1);

%% 3. Read all simulation files
for k = 1:length(files)

    filePath = fullfile(folderPath,files(k).name);

    fprintf('Processing: %s\n',files(k).name);

    fid = fopen(filePath,'r');

    if fid == -1
        warning('Cannot open: %s',files(k).name);
        continue;
    end

    header = cell(8,1);

    for j = 1:8
        header{j} = fgetl(fid);
    end

    fclose(fid);

    channelNames = strsplit(strtrim(header{7}));

    velocityIndex = find(strcmp(channelNames,'Wind1VelX'),1);
    powerIndex = find(strcmp(channelNames,'GenPwr'),1);

    if isempty(velocityIndex) || isempty(powerIndex)
        warning('Required channels missing: %s',files(k).name);
        continue;
    end

    %% Read numerical data
    data = readmatrix(filePath,...
        'FileType','text',...
        'NumHeaderLines',8);

    if isempty(data) || size(data,2) < max(velocityIndex,powerIndex)
        warning('Invalid data: %s',files(k).name);
        continue;
    end

    time = data(:,1);
    velocity = data(:,velocityIndex);
    power = data(:,powerIndex);

    %% Filter data
    valid = time >= ignoreInitialTime & ...
            velocity >= minWindSpeed & ...
            isfinite(velocity) & ...
            isfinite(power);

    time = time(valid);
    velocity = velocity(valid);
    power = power(valid);

    if isempty(velocity)
        warning('No valid data: %s',files(k).name);
        continue;
    end

    %% Store all raw points
    AllVelocity = [AllVelocity;velocity];
    AllPower = [AllPower;power];
    AllTime = [AllTime;time];

    FileNumber = [FileNumber;repmat(k,length(velocity),1)];

    AllFileNames = [AllFileNames;
        repmat(string(files(k).name),length(velocity),1)];

    %% Calculate average for each simulation
    avgVelocity = mean(velocity);
    avgPower = mean(power);

    SimulationResults = [SimulationResults;
        avgVelocity,avgPower];

    SimulationNames = [SimulationNames;
        string(files(k).name)];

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

%% 6. Sort average curve
[AverageWind,idx] = sort(AverageWind);

AveragePower = AveragePower(idx);
StdPower = StdPower(idx);

%% 7. Sort raw data
[AllVelocity,sortIndex] = sort(AllVelocity);

AllPower = AllPower(sortIndex);
AllTime = AllTime(sortIndex);
FileNumber = FileNumber(sortIndex);
AllFileNames = AllFileNames(sortIndex);

%% 8. MATLAB combined plot
figure('Color','w','Position',[100 100 1100 650]);

scatter(AllVelocity,AllPower,8,...
    'MarkerFaceColor',[0.75 0.80 0.85],...
    'MarkerEdgeColor','none',...
    'MarkerFaceAlpha',0.15);

hold on;

plot(AverageWind,AveragePower,'-o',...
    'Color',[0.90 0.25 0.10],...
    'LineWidth',3,...
    'MarkerSize',8,...
    'MarkerFaceColor',[0.90 0.25 0.10]);

grid on;
box on;

xlabel('Wind Velocity X (m/s)');
ylabel('Generator Power (kW)');

title('OPTIMUS 8 MW - Power Curve');

legend('Raw Simulation Data',...
       'Average Power Curve',...
       'Location','best');

set(gca,'FontSize',13,'LineWidth',1.2);

hold off;

%% 9. Prepare Excel tables

RawTable = table(...
    AllFileNames,...
    FileNumber,...
    AllTime,...
    AllVelocity,...
    AllPower,...
    'VariableNames',...
    {'Simulation','SimulationNumber','Time_s',...
     'Wind1VelX_ms','GenPwr_kW'});

AverageTable = table(...
    AverageWind,...
    AveragePower,...
    StdPower,...
    'VariableNames',...
    {'WindVelocity_ms','AverageGenPwr_kW','StdGenPwr_kW'});

SimulationTable = table(...
    SimulationNames,...
    SimulationResults(:,1),...
    SimulationResults(:,2),...
    'VariableNames',...
    {'Simulation','AverageWind_ms','AveragePower_kW'});

%% 10. Export Excel
excelFile = fullfile(folderPath,...
    'OPTIMUS_8MW_Power_Curve.xlsx');

writetable(RawTable,excelFile,...
    'Sheet','Raw Data');

writetable(AverageTable,excelFile,...
    'Sheet','Average Power Curve');

writetable(SimulationTable,excelFile,...
    'Sheet','Individual Simulations');

%% 11. Excel formatting and chart
try

    Excel = actxserver('Excel.Application');

    Excel.Visible = false;
    Excel.DisplayAlerts = false;

    Workbook = Excel.Workbooks.Open(excelFile);

    RawSheet = Workbook.Sheets.Item('Raw Data');
    AvgSheet = Workbook.Sheets.Item('Average Power Curve');
    SimSheet = Workbook.Sheets.Item('Individual Simulations');

    %% Professional colors
    darkBlue = 8404992;
    white = 16777215;

    % Light grey raw points
    lightGrey = 14408667;

    % Orange-red average curve
    orangeRed = 2306075;

    %% Format worksheet headers
    Sheets = {RawSheet,AvgSheet,SimSheet};

    for s = 1:3

        Sheet = Sheets{s};

        Sheet.Rows.Item(1).Font.Bold = true;
        Sheet.Rows.Item(1).Font.Color = white;
        Sheet.Rows.Item(1).Interior.Color = darkBlue;
        Sheet.Rows.Item(1).RowHeight = 28;

        Sheet.Columns.AutoFit;

    end

    %% Number formatting
    RawSheet.Columns.Item(3).NumberFormat = '0.00';
    RawSheet.Columns.Item(4).NumberFormat = '0.00';
    RawSheet.Columns.Item(5).NumberFormat = '#,##0.00';

    AvgSheet.Columns.Item(1).NumberFormat = '0.00';
    AvgSheet.Columns.Item(2).NumberFormat = '#,##0.00';
    AvgSheet.Columns.Item(3).NumberFormat = '#,##0.00';

    SimSheet.Columns.Item(2).NumberFormat = '0.00';
    SimSheet.Columns.Item(3).NumberFormat = '#,##0.00';

    %% Create Power Curve Chart sheet
    ChartSheet = Workbook.Sheets.Add([],Workbook.Sheets.Item(3));
    ChartSheet.Name = 'Power Curve Chart';

    %% Chart dimensions
    lastRaw = height(RawTable)+1;
    lastAvg = height(AverageTable)+1;

    ChartObj = ChartSheet.ChartObjects.Add(30,30,1000,600);

    Chart = ChartObj.Chart;

    Chart.ChartType = -4169; % XY Scatter

    %% Series 1: Raw simulation points
    RawSeries = Chart.SeriesCollection.NewSeries;

    RawSeries.Name = 'Raw Simulation Data';

    RawSeries.XValues = RawSheet.Range(...
        ['D2:D',num2str(lastRaw)]);

    RawSeries.Values = RawSheet.Range(...
        ['E2:E',num2str(lastRaw)]);

    RawSeries.ChartType = -4169;
    RawSeries.MarkerStyle = 8;
    RawSeries.MarkerSize = 2;

    RawSeries.Format.Line.Visible = 0;

    RawSeries.MarkerForegroundColor = lightGrey;
    RawSeries.MarkerBackgroundColor = lightGrey;

    %% Series 2: Average Power Curve
    AvgSeries = Chart.SeriesCollection.NewSeries;

    AvgSeries.Name = 'Average Power Curve';

    AvgSeries.XValues = AvgSheet.Range(...
        ['A2:A',num2str(lastAvg)]);

    AvgSeries.Values = AvgSheet.Range(...
        ['B2:B',num2str(lastAvg)]);

    AvgSeries.ChartType = 74;
    AvgSeries.MarkerStyle = 8;
    AvgSeries.MarkerSize = 9;

    %% Average curve styling
    AvgSeries.Format.Line.Visible = -1;
    AvgSeries.Format.Line.ForeColor.RGB = orangeRed;
    AvgSeries.Format.Line.Weight = 3.5;

    AvgSeries.MarkerForegroundColor = orangeRed;
    AvgSeries.MarkerBackgroundColor = orangeRed;

    %% Bring Average Curve to foreground
    AvgSeries.PlotOrder = Chart.SeriesCollection.Count;

    %% Chart design
    Chart.HasTitle = true;
    Chart.ChartTitle.Text = 'OPTIMUS 8 MW - Power Curve';

    Chart.HasLegend = true;
    Chart.Legend.Position = -4107;

    Chart.Axes(1).HasTitle = true;
    Chart.Axes(1).AxisTitle.Text = 'Wind Velocity (m/s)';

    Chart.Axes(2).HasTitle = true;
    Chart.Axes(2).AxisTitle.Text = 'Generator Power (kW)';

    Chart.ChartArea.Format.Fill.ForeColor.RGB = white;
    Chart.PlotArea.Format.Fill.ForeColor.RGB = white;

    Chart.Axes(1).HasMajorGridlines = true;
    Chart.Axes(2).HasMajorGridlines = true;

    %% Save and close
    Workbook.Save;
    Workbook.Close;

    Excel.Quit;
    delete(Excel);

    fprintf('\nExcel formatting and chart completed!\n');

catch ME

    warning('Excel error: %s',ME.message);

    try
        Workbook.Close(false);
        Excel.Quit;
        delete(Excel);
    catch
    end

end

%% 12. Final results
fprintf('\n====================================\n');
fprintf('OPTIMUS 8 MW Power Curve Completed\n');
fprintf('Raw points: %d\n',length(AllVelocity));
fprintf('Individual simulations: %d\n',height(SimulationTable));
fprintf('Average points: %d\n',height(AverageTable));
fprintf('Excel file: %s\n',excelFile);
fprintf('====================================\n');
