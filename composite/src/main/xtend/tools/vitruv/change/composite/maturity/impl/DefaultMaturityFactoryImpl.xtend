package tools.vitruv.change.composite.maturity.impl

import tools.vitruv.change.atomic.MaturityLevelEnum
import tools.vitruv.change.composite.maturity.DefaultMaturityFactory

/**
 * Default implementation of DefaultMaturityFactory that manages a configurable default maturity level.
 * The default maturity is initialized to DRAFT
 */
public class DefaultMaturityFactoryImpl extends DefaultMaturityFactory {
	private var MaturityLevelEnum defaultMaturity = MaturityLevelEnum.DRAFT

	override getDefaultMaturity() {
		return defaultMaturity
	}

	override setDefaultMaturity(MaturityLevelEnum maturity) {
		this.defaultMaturity = maturity ?: MaturityLevelEnum.DRAFT
		return this.defaultMaturity
	}
}