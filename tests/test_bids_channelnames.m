function test_bids_channelnames()
% TEST_BIDS_CHANNELNAMES  Verify digit channel names and references stay text.

  tmpDir = tempname();
  mkdir(tmpDir);
  cleanupObj = onCleanup(@() local_rmdir(tmpDir)); %#ok<NASGU>

  cases = { ...
    'case 1 (leading zeros 01, 02 and reference)', @() local_case1(tmpDir); ...
    'case 2 (digits without leading zero 1, 2)',   @() local_case2(tmpDir); ...
    'case 3 (mixed names 1, Cz, 007, 1e3)',        @() local_case3(tmpDir); ...
    'case 4 (ordinary names Fz, Cz)',              @() local_case4(tmpDir); ...
    'case 5 (numeric columns and NaN)',            @() local_case5(tmpDir); ...
    'case 6 (events and participants unchanged)',  @() local_case6(tmpDir); ...
    'case 7 (Windows CRLF reference 02)',          @() local_case7(tmpDir); ...
    'case 8 (reference 01 reaches chanlocs.ref)',  @() local_case8(tmpDir) ...
  };

  nFail = 0;
  for iCase = 1:size(cases, 1)
    try
      cases{iCase, 2}();
      fprintf('PASS %s\n', cases{iCase, 1});
    catch ME
      nFail = nFail + 1;
      fprintf('FAIL %s: %s\n', cases{iCase, 1}, ME.message);
    end
  end
  assert(nFail == 0, sprintf('%d of %d test cases failed.', nFail, size(cases, 1)));
end

function local_case1(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-01_task-x_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-01_task-x_electrodes.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\treference\n' ...
    '01\tEOG\tuV\t02\n' ...
    '02\tEEG\tuV\tn/a\n']));
  local_write(elecFile, sprintf([ ...
    'name\tx\ty\tz\n' ...
    '01\t77\t32\t19\n' ...
    '02\t77\t-32\t19\n']));

  EEG = local_make_eeg({'01', '02'});
  [OUT, channelData] = bids_importchanlocs(EEG, chanFile, elecFile);

  assert(isequal({OUT.chanlocs.labels}, {'01', '02'}), ...
    sprintf('expected labels 01, 02, got %s', strjoin({OUT.chanlocs.labels}, ', ')));
  assert(isequal({OUT.chanlocs.type}, {'EOG', 'EEG'}), 'unexpected channel types');
  assert(max(abs([OUT.chanlocs.X] - [77, 77])) < 1e-9, 'unexpected X');
  assert(max(abs([OUT.chanlocs.Y] - [32, -32])) < 1e-9, 'unexpected Y');
  assert(max(abs([OUT.chanlocs.Z] - [19, 19])) < 1e-9, 'unexpected Z');
  assert(ischar(channelData{2, 4}) && strcmp(channelData{2, 4}, '02'), ...
    'expected reference 02 as char');
  assert(ischar(channelData{3, 4}) && strcmp(channelData{3, 4}, 'n/a'), ...
    'expected reference n/a as char');
end

function local_case2(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-02_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-02_electrodes.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\n' ...
    '1\tEEG\tuV\n' ...
    '2\tEEG\tuV\n']));
  local_write(elecFile, sprintf([ ...
    'name\tx\ty\tz\n' ...
    '1\t10\t20\t30\n' ...
    '2\t40\t50\t60\n']));

  EEG = local_make_eeg({'1', '2'});
  OUT = bids_importchanlocs(EEG, chanFile, elecFile);

  assert(isequal({OUT.chanlocs.labels}, {'1', '2'}), ...
    sprintf('expected labels 1, 2, got %s', strjoin({OUT.chanlocs.labels}, ', ')));
  assert(max(abs([OUT.chanlocs.X] - [10, 40])) < 1e-9, 'unexpected X');
  assert(max(abs([OUT.chanlocs.Y] - [20, 50])) < 1e-9, 'unexpected Y');
  assert(max(abs([OUT.chanlocs.Z] - [30, 60])) < 1e-9, 'unexpected Z');
end

function local_case3(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-03_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-03_electrodes.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\n' ...
    '1\tEEG\tuV\n' ...
    'Cz\tEEG\tuV\n' ...
    '007\tEEG\tuV\n' ...
    '1e3\tEEG\tuV\n']));
  local_write(elecFile, sprintf([ ...
    'name\tx\ty\tz\n' ...
    '1e3\t10\t20\t30\n' ...
    '007\tn/a\tn/a\tn/a\n' ...
    '1\t40\t50\t60\n' ...
    'Cz\t0\t0\t85\n']));

  EEG = local_make_eeg({'1', 'Cz', '007', '1e3'});
  OUT = bids_importchanlocs(EEG, chanFile, elecFile);

  assert(isequal({OUT.chanlocs.labels}, {'1', 'Cz', '007', '1e3'}), ...
    sprintf('expected labels 1, Cz, 007, 1e3, got %s', strjoin({OUT.chanlocs.labels}, ', ')));
  assert(abs(OUT.chanlocs(1).X - 40) < 1e-9 && abs(OUT.chanlocs(1).Y - 50) < 1e-9 && abs(OUT.chanlocs(1).Z - 60) < 1e-9, ...
    'unexpected position for channel 1');
  assert(abs(OUT.chanlocs(2).X - 0) < 1e-9 && abs(OUT.chanlocs(2).Y - 0) < 1e-9 && abs(OUT.chanlocs(2).Z - 85) < 1e-9, ...
    'unexpected position for channel Cz');
  assert(isempty(OUT.chanlocs(3).X) && isempty(OUT.chanlocs(3).Y) && isempty(OUT.chanlocs(3).Z), ...
    'expected empty X, Y, Z for n/a electrode 007');
  assert(abs(OUT.chanlocs(4).X - 10) < 1e-9 && abs(OUT.chanlocs(4).Y - 20) < 1e-9 && abs(OUT.chanlocs(4).Z - 30) < 1e-9, ...
    'unexpected position for channel 1e3');
end

function local_case4(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-04_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-04_electrodes.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\treference\n' ...
    'Fz\tEEG\tuV\tCz\n' ...
    'Cz\tEEG\tuV\tn/a\n']));
  local_write(elecFile, sprintf([ ...
    'name\tx\ty\tz\n' ...
    'Fz\t60\t0\t60\n' ...
    'Cz\t0\t0\t85\n']));

  EEG = local_make_eeg({'Fz', 'Cz'});
  OUT = bids_importchanlocs(EEG, chanFile, elecFile);

  assert(isequal({OUT.chanlocs.labels}, {'Fz', 'Cz'}), 'unexpected ordinary labels');
  assert(isequal({OUT.chanlocs.type}, {'EEG', 'EEG'}), 'unexpected ordinary types');
  assert(max(abs([OUT.chanlocs.X] - [60, 0])) < 1e-9, 'unexpected ordinary X');
  assert(max(abs([OUT.chanlocs.Y] - [0, 0])) < 1e-9, 'unexpected ordinary Y');
  assert(max(abs([OUT.chanlocs.Z] - [60, 85])) < 1e-9, 'unexpected ordinary Z');
end

function local_case5(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-05_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-05_electrodes.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\tsampling_frequency\tlow_cutoff\n' ...
    '01\tEEG\tuV\t500\t0.1\n' ...
    '02\tEEG\tuV\t500\tn/a\n']));
  local_write(elecFile, sprintf([ ...
    'name\tx\ty\tz\n' ...
    '01\t77\t32\t19\n' ...
    '02\tn/a\t-32\t19\n']));

  chanTbl = bids_loadfile(chanFile, '');
  elecTbl = bids_loadfile(elecFile, '');

  assert(isa(chanTbl{2, 4}, 'double') && isequal(chanTbl{2, 4}, 500), 'sampling_frequency row 1 not double 500');
  assert(isa(chanTbl{3, 4}, 'double') && isequal(chanTbl{3, 4}, 500), 'sampling_frequency row 2 not double 500');
  assert(isa(chanTbl{2, 5}, 'double') && abs(chanTbl{2, 5} - 0.1) < 1e-12, 'low_cutoff row 1 not double 0.1');
  assert(isa(chanTbl{3, 5}, 'double') && isnan(chanTbl{3, 5}), 'low_cutoff n/a did not become NaN');
  assert(isa(elecTbl{2, 2}, 'double') && isequal(elecTbl{2, 2}, 77), 'x not double');
  assert(isa(elecTbl{2, 3}, 'double') && isequal(elecTbl{2, 3}, 32), 'y not double');
  assert(isa(elecTbl{2, 4}, 'double') && isequal(elecTbl{2, 4}, 19), 'z not double');
  assert(isa(elecTbl{3, 2}, 'double') && isnan(elecTbl{3, 2}), 'x n/a did not become NaN');
  assert(isa(elecTbl{3, 3}, 'double') && isequal(elecTbl{3, 3}, -32), 'y row 2 not double');
  assert(isa(elecTbl{3, 4}, 'double') && isequal(elecTbl{3, 4}, 19), 'z row 2 not double');
end

function local_case6(tmpDir)
  eventsFile = fullfile(tmpDir, 'sub-01_task-x_events.tsv');
  partFile   = fullfile(tmpDir, 'participants.tsv');
  local_write(eventsFile, sprintf([ ...
    'onset\tduration\tname\n' ...
    '1.5\t0.2\t01\n']));
  local_write(partFile, sprintf([ ...
    'participant_id\tname\tage\n' ...
    'sub-01\t01\t25\n']));

  evTbl   = bids_loadfile(eventsFile, '');
  partTbl = bids_loadfile(partFile, '');

  assert(isa(evTbl{2, 3}, 'double') && isequal(evTbl{2, 3}, 1), ...
    'expected events.tsv name 01 to stay numeric 1');
  assert(isa(partTbl{2, 2}, 'double') && isequal(partTbl{2, 2}, 1), ...
    'expected participants.tsv name 01 to stay numeric 1');
end

function local_case7(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-07_channels.tsv');
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\treference\r\n' ...
    '01\tEOG\tuV\t02\r\n' ...
    '02\tEEG\tuV\tn/a\r\n']));

  chanTbl = bids_loadfile(chanFile, '');

  assert(ischar(chanTbl{2, 4}) && strcmp(chanTbl{2, 4}, '02'), ...
    'expected reference 02 as char without carriage return');
  assert(~any(chanTbl{2, 4} == char(13)), 'carriage return remained in reference');
  assert(ischar(chanTbl{2, 1}) && strcmp(chanTbl{2, 1}, '01'), ...
    'expected name 01 as char');
end

function local_case8(tmpDir)
  chanFile = fullfile(tmpDir, 'sub-08_channels.tsv');
  elecFile = fullfile(tmpDir, 'sub-08_electrodes.tsv'); % not written
  local_write(chanFile, sprintf([ ...
    'name\ttype\tunits\treference\n' ...
    '01\tEEG\tuV\tn/a\n' ...
    '02\tEEG\tuV\t01\n' ...
    '03\tEEG\tuV\t01\n']));

  OUT = bids_importchanlocs(local_make_eeg({'01', '02', '03'}), chanFile, elecFile);

  assert(isequal({OUT.chanlocs.labels}, {'01', '02', '03'}), 'unexpected labels');
  assert(isempty(OUT.chanlocs(1).ref), 'expected no reference for n/a');
  assert(isequal({OUT.chanlocs(2:3).ref}, {'01', '01'}), ...
    'expected reference 01 as text in chanlocs.ref');
end

function EEG = local_make_eeg(labels)
  n = numel(labels);
  EEG = eeg_emptyset();
  EEG.data = zeros(n, 100);
  EEG.nbchan = n;
  EEG.pnts = 100;
  EEG.trials = 1;
  EEG.srate = 100;
  EEG.xmin = 0;
  EEG.chanlocs = struct('labels', labels);
  EEG = eeg_checkset(EEG);
end

function local_write(filePath, textData)
  fid = fopen(filePath, 'wb');
  assert(fid >= 0, sprintf('Could not open %s for writing', filePath));
  closeObj = onCleanup(@() fclose(fid)); %#ok<NASGU>
  fwrite(fid, textData, 'char');
end

function local_rmdir(dirPath)
  if exist(dirPath, 'dir')
    rmdir(dirPath, 's');
  end
end
