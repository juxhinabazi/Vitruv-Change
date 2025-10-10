package tools.vitruv.change.composite.maturity.impl

import java.util.ArrayList
import java.util.List
import tools.vitruv.change.atomic.EChange
import tools.vitruv.change.atomic.MaturityLevelEnum
import tools.vitruv.change.composite.description.TransactionalChange
import tools.vitruv.change.composite.description.VitruviusChangeFactory
import tools.vitruv.change.composite.maturity.MaturityChangeStrategy
import tools.vitruv.change.composite.maturity.DefaultMaturityFactory

/**
 * Default implementation of MaturityChangeStrategy that splits TransactionalChanges
 * based on the maturity levels of their contained EChanges.
 */
class MaturityChangeStrategyImpl implements MaturityChangeStrategy {
	val VitruviusChangeFactory factory = VitruviusChangeFactory.getInstance()
	val DefaultMaturityFactory defaultMaturityFactory = DefaultMaturityFactory.getInstance()
	
	override <Element> splitByMaturity(List<TransactionalChange<Element>> transactionalChanges) {
		val result = new ArrayList<TransactionalChange<Element>>()
		
		for (transactionalChange : transactionalChanges) {
			result.addAll(splitSingleTransactionalChange(transactionalChange))
		}
		
		return result
	}
	
	/**
	 * Splits a single TransactionalChange into multiple TransactionalChanges based on 
	 * the maturity levels of its EChanges. Changes with the same maturity level are grouped together.
	 * The order of changes is preserved.
	 * 
	 * @param transactionalChange the TransactionalChange to split
	 * @return a list of TransactionalChanges, each containing EChanges with the same maturity level
	 */
	private def <Element> List<TransactionalChange<Element>> splitSingleTransactionalChange(TransactionalChange<Element> transactionalChange) {
		val result = new ArrayList<TransactionalChange<Element>>()
		val eChanges = transactionalChange.EChanges
		
		if (eChanges.empty) {
			result.add(transactionalChange)
			return result
		}
		
		var currentBatch = new ArrayList<EChange<Element>>()
		var MaturityLevelEnum currentMaturity = null
		
		for (eChange : eChanges) {
			val changeMaturity = getEffectiveMaturity(eChange)
			
			if (currentMaturity === null) {
				currentMaturity = changeMaturity
				currentBatch.add(eChange)
			} else if (currentMaturity == changeMaturity) {
				currentBatch.add(eChange)
			} else {
				val newTransactionalChange = createTransactionalChangeWithUserInteractions(currentBatch, transactionalChange)
				result.add(newTransactionalChange)

				currentBatch = new ArrayList<EChange<Element>>()
				currentBatch.add(eChange)
				currentMaturity = changeMaturity
			}
		}
		
		if (!currentBatch.empty) {
			val newTransactionalChange = createTransactionalChangeWithUserInteractions(currentBatch, transactionalChange)
			result.add(newTransactionalChange)
		}
		
		return result
	}
	
	/**
	 * Gets the effective maturity level of an EChange. If the EChange has no maturity set,
	 * return default maturity.
	 * 
	 * @param eChange the EChange to get the maturity for
	 * @return the effective maturity level
	 */
	private def MaturityLevelEnum getEffectiveMaturity(EChange<?> eChange) {
		return eChange.maturity ?: defaultMaturityFactory.defaultMaturity
	}
	
	/**
	 * Creates a new TransactionalChange from a list of EChanges and copies user interactions
	 * from the original TransactionalChange.
	 * 
	 * @param eChanges the EChanges to include in the new TransactionalChange
	 * @param originalChange the original TransactionalChange to copy user interactions from
	 * @return a new TransactionalChange with the specified EChanges and copied user interactions
	 */
	private def <Element> TransactionalChange<Element> createTransactionalChangeWithUserInteractions(
		List<EChange<Element>> eChanges, 
		TransactionalChange<Element> originalChange
	) {
		val newTransactionalChange = factory.createTransactionalChange(eChanges)

		if (originalChange.userInteractions !== null && !originalChange.userInteractions.empty) {
			newTransactionalChange.setUserInteractions(originalChange.userInteractions)
		}
		
		return newTransactionalChange
	}
}