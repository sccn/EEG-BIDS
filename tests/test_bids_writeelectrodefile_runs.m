function test_bids_writeelectrodefile_runs()
% Runs share coordinate metadata but keep their own electrode positions.

  sample = fullfile(fileparts(which('eeglab')), 'sample_data');
  recording = fullfile(sample, 'eeglab_data.set');
  EEG = eeg_checkset(pop_loadset('filename', 'eeglab_data.set', 'filepath', sample));
  EEG.chaninfo.BIDS = struct('EEGCoordinateSystem', 'CTF', 'EEGCoordinateUnits', 'mm');
  run1 = 'sub-01_task-rest_run-01';
  run2 = 'sub-01_task-rest_run-02';
  coord = 'sub-01_coordsystem.json';
  cases = {@positions, @session, @noRun, @parent, @spaces, @frames, @units, @mixedRuns, @replace, @roundTrip};
  failures = 0;
  for k = 1:numel(cases)
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's')); %#ok<NASGU>
    try
      cases{k}(folder);
      fprintf('PASS %s\n', func2str(cases{k}));
    catch err
      failures = failures + 1;
      fprintf('FAIL %s: %s\n', func2str(cases{k}), getReport(err, 'basic'));
    end
  end
  assert(failures == 0, '%d run cases failed', failures);

  function positions(root)
    second = EEG;
    second.chanlocs(1).X = EEG.chanlocs(1).X + 1;
    bids_writeelectrodefile(EEG, fullfile(root, run1), 'export', 'on');
    bids_writeelectrodefile(second, fullfile(root, run2), 'export', 'on');
    for n = 1:2
      rows = bids_loadfile(fullfile(root, sprintf('sub-01_run-%02d_electrodes.tsv', n)));
      x = rows{2, 2};
      assert(abs(x - (EEG.chanlocs(1).X + n - 1)) < 1e-6);
    end
    assert(isscalar(dir(fullfile(root, '*coordsystem.json'))) && isfile(fullfile(root, coord)));
  end

  function session(root)
    bids_writeelectrodefile(EEG, fullfile(root, 'sub-01_ses-02_task-rest_run-01'), 'export', 'on');
    assert(isfile(fullfile(root, 'sub-01_ses-02_coordsystem.json')));
  end

  function noRun(root)
    bids_writeelectrodefile(EEG, fullfile(root, 'sub-01_task-rest'), 'export', 'on');
    assert(isfile(fullfile(root, 'sub-01_electrodes.tsv')) && isfile(fullfile(root, coord)));
  end

  function parent(root)
    sub = fullfile(root, 'my_run-1');
    mkdir(sub);
    bids_writeelectrodefile(EEG, fullfile(sub, run1), 'export', 'on');
    assert(isfile(fullfile(sub, coord)) && isfile(fullfile(sub, 'sub-01_run-01_electrodes.tsv')));
  end

  function spaces(root)
    data = EEG;
    system = EEG.chaninfo.BIDS;
    system.space = 'head';
    data.chaninfo.BIDS = struct('coordsystems', {{system}});
    bids_writeelectrodefile(data, fullfile(root, run1), 'export', 'on');
    assert(isfile(fullfile(root, 'sub-01_space-head_coordsystem.json')));
  end

  function frames(root)
    first = EEG;
    first.chaninfo.BIDS.EEGCoordinateSystem = 'CapTrak';
    conflict(root, first, EEG, run2);
  end

  function units(root)
    second = EEG;
    second.chaninfo.BIDS.EEGCoordinateUnits = 'cm';
    conflict(root, EEG, second, run2);
  end

  function mixedRuns(root)
    second = EEG;
    second.chaninfo.BIDS.EEGCoordinateUnits = 'cm';
    conflict(root, EEG, second, 'sub-01_task-odd');
  end

  function conflict(root, first, second, secondName)
    bids_writeelectrodefile(first, fullfile(root, run1), 'export', 'on');
    filename = fullfile(root, coord);
    before = fileread(filename);
    try
      bids_writeelectrodefile(second, fullfile(root, secondName), 'export', 'on');
    catch err
      assert(strcmp(err.identifier, 'bids_writeelectrodefile:CoordinateConflict'));
      assert(contains(err.message, filename) && strcmp(before, fileread(filename)));
      return;
    end
    error('Expected a coordinate conflict');
  end

  function replace(root)
    base = fullfile(root, 'sub-01_task-rest');
    bids_writeelectrodefile(EEG, base, 'export', 'on');
    second = EEG;
    second.chaninfo.BIDS.EEGCoordinateSystem = 'CapTrak';
    bids_writeelectrodefile(second, base, 'export', 'on');
    out = jsondecode(fileread(fullfile(root, coord)));
    assert(strcmp(out.EEGCoordinateSystem, 'CapTrak'));
  end

  function roundTrip(root)
    target = fullfile(root, 'bids');
    subject.file = {recording recording};
    subject.run = [1 2];
    bids_export(subject, 'targetdir', target, 'tInfo', struct('TaskName', 'rest'), ...
      'eInfoDesc', struct('onset', struct('Description', 'Event onset in seconds')), ...
      'elecexport', 'on', 'exportformat', 'eeglab');
    systems = dir(fullfile(target, '**', '*coordsystem.json'));
    electrodes = dir(fullfile(target, '**', '*electrodes.tsv'));
    assert(isscalar(systems) && ~contains(systems.name, '_run-'));
    assert(numel(electrodes) == 2 && all(contains({electrodes.name}, '_run-')));
    [~, sets] = pop_importbids(target, 'outputdir', fullfile(root, 'out'), 'bidscoord', 'on');
    assert(numel(sets) == 2);
    for n = 1:2
      info = sets(n).chaninfo.BIDS;
      assert(isfield(info, 'EEGCoordinateSystem') && ~isfield(info, 'coordsystems'));
    end
  end
end
