// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Lorenz Leslie Espinosa

let suite = TestSuite()
suite.run("Touch frames") { TouchFrameTests.run(suite) }
suite.run("Edges and sections") { TrackpadEdgeRecognizerTests.run(suite) }
suite.run("Middle click") { MiddleClickTests.run(suite) }
suite.run("Actions and system") { SystemTests.run(suite) }
suite.finish()
