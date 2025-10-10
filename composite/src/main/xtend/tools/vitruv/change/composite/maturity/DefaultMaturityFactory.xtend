package tools.vitruv.change.composite.maturity

import java.util.List
import tools.vitruv.change.atomic.MaturityLevelEnum
import tools.vitruv.change.composite.maturity.impl.DefaultMaturityFactoryImpl

public abstract class DefaultMaturityFactory {
    static DefaultMaturityFactory instance;
	
	protected new() {}
	
	static def DefaultMaturityFactory getInstance() {
		if (instance === null) {
			instance = new DefaultMaturityFactoryImpl();
		}
		return instance;
	}

    def MaturityLevelEnum getDefaultMaturity()

	def MaturityLevelEnum setDefaultMaturity(MaturityLevelEnum maturity)
}
