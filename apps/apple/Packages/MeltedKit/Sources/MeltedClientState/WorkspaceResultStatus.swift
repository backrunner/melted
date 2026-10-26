// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import MeltedCore

/// Associates list availability with the query that produced it. Retained content
/// after a failed refresh must not be presented as the answer to a new query.
public enum WorkspaceResultStatus: Equatable, Sendable {
    case idle
    case loading(FilterSelection)
    case ready(FilterSelection)
    case failed(FilterSelection, String)
}
