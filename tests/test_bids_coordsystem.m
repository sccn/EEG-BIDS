function test_bids_coordsystem()
% TEST_BIDS_COORDSYSTEM  Import electrodes and landmarks, then export in the source frame.

  root = tempname;
  folder = fullfile(root, 'sub-01', 'eeg');
  mkdir(folder);
  cleanup = onCleanup(@() rmdir(root, 's')); %#ok<NASGU>
  writeFile(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
  base = fullfile(folder, 'sub-01');
  elec = [base '_electrodes.tsv'];
  coord = [base '_coordsystem.json'];
  raw = [-32 77 19; 32 77 19];
  als = [77 32 19; 77 -32 19];
  rows = sprintf('name\tx\ty\tz\nC0\t-32\t77\t19\nC1\t32\t77\t19\n');
  writeFile(elec, rows);
  cap = struct('EEGCoordinateSystem', 'CapTrak', 'EEGCoordinateUnits', 'mm');
  ctf = struct('EEGCoordinateSystem', 'CTF', 'EEGCoordinateUnits', 'mm');

  sample = fullfile(fileparts(which('eeglab')), 'sample_data');
  recording = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
  EEG = pop_select(recording, 'channel', [1 2], 'point', [1 256]);
  EEG.chanlocs = struct('labels', {'C0' 'C1'});
  EEG = eeg_checkset(EEG);

  cases = { ...
    'CapTrak electrodes', @direct; ...
    'pop_importbids', @fullImport; ...
    'ALS, unknown and missing frames', @unchanged; ...
    'lowercase and MNI frames', @named; ...
    'landmark frames', @landmarks; ...
    'CapTrak and CTF round trips', @roundTrip; ...
    'missing position', @missing; ...
    'matching space', @spaces; ...
    'Neuromag landmarks before eeg_checkset', @neuromag ...
  };
  failures = 0;
  for k = 1:size(cases, 1)
    try
      writeFile(coord, jsonencode(cap));
      cases{k, 2}();
      fprintf('PASS %d %s\n', k, cases{k, 1});
    catch err
      failures = failures + 1;
      fprintf('FAIL %d %s: %s\n', k, cases{k, 1}, getReport(err, 'basic'));
    end
  end
  assert(failures == 0, '%d coordinate system cases failed', failures);

  function direct()
    % Existing angles from the dataset must be replaced along with X and Y.
    old = bids_importchanlocs(EEG, '', elec);
    [out, ~, table] = bids_importchanlocs(old, '', elec, {coord});
    assert(isequal(cell2mat(table(2:3, 2:4)), raw));
    checkXYZ(out.chanlocs, als);
    assert(abs(out.chanlocs(1).theta + 22.6) < 0.1);
  end

  function fullImport()
    writeFile([base '_task-rest_eeg.json'], sprintf('{"TaskName":"rest","SamplingFrequency":%g}', EEG.srate));
    pop_saveset(EEG, 'filename', 'sub-01_task-rest_eeg.set', 'filepath', folder);
    channels = [base '_task-rest_channels.tsv'];
    writeFile(channels, sprintf('name\ttype\tunits\nC0\tEEG\tuV\nC1\tEEG\tuV\n'));
    for i = 1:4
      if i == 2, delete(channels); end
      flag = 'on';
      if i >= 3, flag = 'off'; end
      if i == 4
        % Skipping unusable landmarks must still respect the electrode frame.
        frame = cap;
        frame.AnatomicalLandmarkCoordinates = 'n/a';
        writeFile(coord, jsonencode(frame));
      end
      [~, sets] = pop_importbids(root, 'outputdir', fullfile(root, sprintf('out%d', i)), 'bidscoord', flag);
      checkXYZ(sets(1).chanlocs, als);
      assert(abs(sets(1).chanlocs(1).theta + 22.6) < 0.1);
      assert(strcmp(sets(1).chaninfo.nosedir, '+X'));
      assert(isfield(sets(1).chaninfo, 'BIDS') == strcmp(flag, 'on'));
    end
  end

  function unchanged()
    for frame = {ctf, struct('EEGCoordinateSystem', 'EEGLAB'), ...
        struct('EEGCoordinateSystem', 'Other', 'EEGCoordinateSystemDescription', 'EEGLAB'), ...
        struct('EEGCoordinateSystem', 'Other'), struct('iEEGCoordinateSystem', 'MNI305')}
      writeFile(coord, jsonencode(frame{1}));
      out = bids_importchanlocs(EEG, '', elec, {coord});
      checkXYZ(out.chanlocs, raw);
    end
    delete(coord);
    out = bids_importchanlocs(EEG, '', elec);
    checkXYZ(out.chanlocs, raw);
  end

  function named()
    for name = {'captrak', 'MNI152NLin2009cAsym'}
      writeFile(coord, jsonencode(struct('EEGCoordinateSystem', name{1})));
      out = bids_importchanlocs(EEG, '', elec, {coord});
      checkXYZ(out.chanlocs, als);
    end
  end

  function landmarks()
    frame = cap;
    frame.AnatomicalLandmarkCoordinates = struct('LPA', [-80 0 0], 'NAS', [0 100 0]);
    frame.AnatomicalLandmarkCoordinateUnits = 'mm';
    for name = {'', 'CapTrak', 'CTF'}
      if ~isempty(name{1}), frame.AnatomicalLandmarkCoordinateSystem = name{1}; end
      writeFile(coord, jsonencode(frame));
      out = bids_importcoordsystemfile(EEG, coord);
      fid = out.chaninfo.nodatchans;
      [~, idx] = ismember({'LPA', 'NAS'}, {fid.labels});
      if strcmp(name{1}, 'CTF')
        checkXYZ(fid(idx), [-80 0 0; 0 100 0]);
      else
        checkXYZ(fid(idx), [0 80 0; 100 0 0]);
      end
    end
  end

  function neuromag()
    % pop_fileio reads the landmarks while Neuromag sensors still face +Y.
    data = pop_select(recording, 'channel', 1:3, 'point', [1 256]);
    data.chanlocs = struct('labels', {'M1' 'M2' 'M3'}, ...
      'X', {0 -80 80}, 'Y', {100 0 0}, 'Z', {0 0 0});
    data.chanlocs = convertlocs(data.chanlocs, 'cart2all');
    data.chaninfo.nosedir = '+Y';
    data.chaninfo.unit = 'mm';
    frame.AnatomicalLandmarkCoordinateSystem = 'ElektaNeuromag';
    frame.AnatomicalLandmarkCoordinateUnits = 'mm';
    frame.AnatomicalLandmarkCoordinates = struct('NAS', [0 100 0], 'LPA', [-80 0 0], 'RPA', [80 0 0]);
    writeFile(coord, jsonencode(frame));
    out = bids_importcoordsystemfile(data, coord);
    out = eeg_checkset(out);
    assert(strcmp(out.chaninfo.nosedir, '+X'));
    checkXYZ(out.chanlocs, [100 0 0; 0 80 0; 0 -80 0]);
    fid = out.chaninfo.nodatchans;
    [~, idx] = ismember({'NAS', 'LPA', 'RPA'}, {fid.labels});
    checkXYZ(fid(idx), xyz(out.chanlocs));
  end

  function roundTrip()
    mkdir(fullfile(root, 'export'));
    prefix = fullfile(root, 'export', 'sub-01');
    for frame = {cap, ctf}
      writeFile(coord, jsonencode(frame{1}));
      first = bids_importchanlocs(EEG, '', elec, {coord});
      first = bids_importcoordsystemfile(first, coord);
      bids_writeelectrodefile(first, prefix, 'export', 'on');
      file = [prefix '_electrodes.tsv'];
      data = bids_loadfile(file, '');
      assert(max(abs(cell2mat(data(2:3, 2:4)) - raw), [], 'all') < 1e-6);
      second = bids_importchanlocs(EEG, '', file, {[prefix '_coordsystem.json']});
      checkXYZ(second.chanlocs, xyz(first.chanlocs));
    end
  end

  function missing()
    file = [base '_missing_electrodes.tsv'];
    writeFile(file, sprintf('name\tx\ty\tz\nC0\t-32\t77\t19\nC1\tn/a\tn/a\tn/a\n'));
    old = bids_importchanlocs(EEG, '', elec);
    out = bids_importchanlocs(old, '', file, {coord});
    checkXYZ(out.chanlocs(1), als(1, :));
    assert(isempty(xyz(out.chanlocs(2))) && isempty(out.chanlocs(2).theta));
  end

  function spaces()
    file = [base '_space-CapTrak_electrodes.tsv'];
    files = {[base '_space-CTF_coordsystem.json'], [base '_space-CapTrak_coordsystem.json']};
    writeFile(file, rows);
    writeFile(files{1}, jsonencode(ctf));
    writeFile(files{2}, jsonencode(cap));
    out = bids_importchanlocs(EEG, '', file, files);
    checkXYZ(out.chanlocs, als);
  end
end

function values = xyz(loc)
  values = [[loc.X]' [loc.Y]' [loc.Z]'];
end

function checkXYZ(loc, expected)
  actual = xyz(loc);
  assert(isequal(size(actual), size(expected)) && max(abs(actual(:) - expected(:))) < 1e-6, ...
    'Expected %s, got %s', mat2str(expected), mat2str(actual));
end

function writeFile(path, contents)
  fid = fopen(path, 'w');
  assert(fid >= 0, 'Could not write %s', path);
  fprintf(fid, '%s', contents);
  fclose(fid);
end
