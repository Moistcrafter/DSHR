//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import Markdown

extension Markup {

  /// A unique ID of the markdown node, formed by using the path from root.
  var id: String {
    var node: (any Markup)? = self
    var path = [String]()
    while let current = node, let parent = current.parent {
      path.append(String(current.indexInParent))
      node = parent
    }
    return path.reversed().joined(separator: "-")
  }
}
