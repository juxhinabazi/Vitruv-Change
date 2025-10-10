package tools.vitruv.change.composite.maturity

import java.util.ArrayList
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.Test
import tools.vitruv.change.atomic.MaturityLevelEnum
import tools.vitruv.change.atomic.TypeInferringAtomicEChangeFactory
import tools.vitruv.change.composite.description.TransactionalChange
import tools.vitruv.change.composite.description.VitruviusChangeFactory
import tools.vitruv.change.composite.maturity.MaturityChangeStrategy
import tools.vitruv.change.composite.maturity.impl.MaturityChangeStrategyImpl
import tools.vitruv.change.testutils.RegisterMetamodelsInStandalone
import tools.vitruv.change.testutils.TestProjectManager
import allElementTypes.Root
import allElementTypes.NonRoot

import static org.hamcrest.MatcherAssert.assertThat
import static org.hamcrest.Matchers.*
import static org.junit.jupiter.api.Assertions.assertEquals
import static tools.vitruv.change.testutils.metamodels.AllElementTypesCreators.aet

class MaturityChangeStrategyTest {
	
	MaturityChangeStrategy strategy
	VitruviusChangeFactory factory
	TypeInferringAtomicEChangeFactory changeFactory
	
	Root root
	NonRoot nonRoot1
	NonRoot nonRoot2
	NonRoot nonRoot3
	
	@BeforeEach
	def void setUp() {
		strategy = new MaturityChangeStrategyImpl()
		factory = VitruviusChangeFactory.getInstance()
		changeFactory = TypeInferringAtomicEChangeFactory.getInstance()
		
		root = aet.Root
		nonRoot1 = aet.NonRoot => [id = "nonRoot1"]
		nonRoot2 = aet.NonRoot => [id = "nonRoot2"]
		nonRoot3 = aet.NonRoot => [id = "nonRoot3"]
	}
	
	@Test
	def void testSplitByMaturityEmptyList() {
		val input = new ArrayList<TransactionalChange<Object>>()
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, is(empty()))
	}
	
	@Test
	def void testSplitByMaturitySingleTransactionalChangeWithSameMaturity() {
		val draftChange1 = changeFactory.createCreateEObjectChange(nonRoot1)
		draftChange1.maturity = MaturityLevelEnum.DRAFT
		
		val draftChange2 = changeFactory.createCreateEObjectChange(nonRoot2)
		draftChange2.maturity = MaturityLevelEnum.DRAFT
		
		val transactionalChange = factory.createTransactionalChange(#[draftChange1, draftChange2])
		val input = #[transactionalChange]
		
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(1))
		assertThat(result.get(0).EChanges, hasSize(2))
		assertEquals(MaturityLevelEnum.DRAFT, result.get(0).maturityLevel)
	}
	
	@Test
	def void testSplitByMaturitySingleTransactionalChangeWithDifferentMaturity() {
		val draftChange = changeFactory.createCreateEObjectChange(nonRoot1)
		draftChange.maturity = MaturityLevelEnum.DRAFT
		
		val reviewedChange = changeFactory.createCreateEObjectChange(nonRoot2)
		reviewedChange.maturity = MaturityLevelEnum.REVIEWED
		
		val finalChange = changeFactory.createCreateEObjectChange(nonRoot3)
		finalChange.maturity = MaturityLevelEnum.FINAL
		
		val transactionalChange = factory.createTransactionalChange(#[draftChange, reviewedChange, finalChange])
		val input = #[transactionalChange]
		
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(3))
		
		assertThat(result.get(0).EChanges, hasSize(1))
		assertEquals(MaturityLevelEnum.DRAFT, result.get(0).maturityLevel)
		
		assertThat(result.get(1).EChanges, hasSize(1))
		assertEquals(MaturityLevelEnum.REVIEWED, result.get(1).maturityLevel)
		
		assertThat(result.get(2).EChanges, hasSize(1))
		assertEquals(MaturityLevelEnum.FINAL, result.get(2).maturityLevel)
	}
	
	@Test
	def void testSplitByMaturityMultipleTransactionalChanges() {
		val draftChange1 = changeFactory.createCreateEObjectChange(nonRoot1)
		draftChange1.maturity = MaturityLevelEnum.DRAFT
		
		val reviewedChange1 = changeFactory.createCreateEObjectChange(nonRoot2)
		reviewedChange1.maturity = MaturityLevelEnum.REVIEWED
		
		val transactionalChange1 = factory.createTransactionalChange(#[draftChange1, reviewedChange1])
		
		val finalChange = changeFactory.createCreateEObjectChange(nonRoot3)
		finalChange.maturity = MaturityLevelEnum.FINAL
		
		val transactionalChange2 = factory.createTransactionalChange(#[finalChange])
		
		val input = #[transactionalChange1, transactionalChange2]
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(3))
		assertEquals(MaturityLevelEnum.DRAFT, result.get(0).maturityLevel)
		assertEquals(MaturityLevelEnum.REVIEWED, result.get(1).maturityLevel)
		assertEquals(MaturityLevelEnum.FINAL, result.get(2).maturityLevel)
	}
	
	@Test
	def void testSplitByMaturityNullMaturityDefaultsToDraft() {
		val nullMaturityChange = changeFactory.createCreateEObjectChange(nonRoot1)
		nullMaturityChange.maturity = null
		
		val draftChange = changeFactory.createCreateEObjectChange(nonRoot2)
		draftChange.maturity = MaturityLevelEnum.DRAFT
		
		val transactionalChange = factory.createTransactionalChange(#[nullMaturityChange, draftChange])
		val input = #[transactionalChange]
		
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(1))
		assertThat(result.get(0).EChanges, hasSize(2))
		assertEquals(MaturityLevelEnum.DRAFT, result.get(0).maturityLevel)
	}
	
	@Test
	def void testSplitByMaturityOrderPreservation() {
		val draftChange1 = changeFactory.createCreateEObjectChange(nonRoot1)
		draftChange1.maturity = MaturityLevelEnum.DRAFT
		
		val reviewedChange = changeFactory.createCreateEObjectChange(nonRoot2)
		reviewedChange.maturity = MaturityLevelEnum.REVIEWED
		
		val draftChange2 = changeFactory.createCreateEObjectChange(nonRoot3)
		draftChange2.maturity = MaturityLevelEnum.DRAFT
		
		val transactionalChange = factory.createTransactionalChange(#[draftChange1, reviewedChange, draftChange2])
		val input = #[transactionalChange]
		
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(3))
		
		assertEquals(draftChange1, result.get(0).EChanges.get(0))
		assertEquals(reviewedChange, result.get(1).EChanges.get(0))
		assertEquals(draftChange2, result.get(2).EChanges.get(0))
	}
	
	@Test
	def void testSplitByMaturityEmptyTransactionalChange() {
		val emptyTransactionalChange = factory.createTransactionalChange(#[])
		val input = #[emptyTransactionalChange]
		
		val result = strategy.splitByMaturity(input)
		
		assertThat(result, hasSize(1))
		assertThat(result.get(0).EChanges, is(empty()))
	}
}