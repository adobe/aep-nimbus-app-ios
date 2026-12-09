//
//  OrderActivityWidgetBundle.swift
//  OrderActivityWidget
//
//  Created by Shubham Shinde on 30/07/26.
//

import WidgetKit
import SwiftUI

@main
struct OrderActivityWidgetBundle: WidgetBundle {
    var body: some Widget {
        OrderActivityLiveActivity()
        FoodDeliveryLiveActivity()
    }
}
